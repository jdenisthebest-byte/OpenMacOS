#import <AppKit/AppKit.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

// BOMStore and CoreUI color rendition layout documented by car-unpacker-py.
typedef struct { const uint8_t *bytes; size_t size; } Slice;
typedef struct { Slice file, index, variables; uint32_t slots; } Catalog;

static Slice Subslice(Slice data, size_t offset, size_t length) {
    if (offset > data.size || length > data.size - offset) return (Slice){0};
    return (Slice){data.bytes + offset, length};
}

static uint32_t Read32BE(const uint8_t *p) {
    return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3];
}

static uint32_t Read32LE(const uint8_t *p) {
    uint32_t value;
    memcpy(&value, p, sizeof(value));
    return value;
}

static Slice Block(Catalog catalog, uint32_t slot) {
    if (!slot || slot >= catalog.slots) return (Slice){0};
    const uint8_t *entry = catalog.index.bytes + 4 + (size_t)slot * 8;
    return Subslice(catalog.file, Read32BE(entry), Read32BE(entry + 4));
}

static Slice NamedBlock(Catalog catalog, const char *name) {
    Slice table = catalog.variables;
    if (table.size < 4) return (Slice){0};
    uint32_t count = Read32BE(table.bytes);
    size_t length = strlen(name), cursor = 4;
    for (uint32_t entry = 0; entry < count; entry++) {
        Slice header = Subslice(table, cursor, 5);
        if (!header.bytes) break;
        Slice key = Subslice(table, cursor + 5, header.bytes[4]);
        if (!key.bytes) break;
        if (key.size == length && !memcmp(key.bytes, name, length)) return Block(catalog, Read32BE(header.bytes));
        cursor += 5 + key.size;
    }
    return (Slice){0};
}

static void ReadTree(Catalog catalog, const char *name, void (^visit)(Slice value, Slice key)) {
    Slice tree = NamedBlock(catalog, name);
    if (tree.size < 20 || memcmp(tree.bytes, "tree", 4)) return;
    uint32_t node = Read32BE(tree.bytes + 8);
    for (uint32_t visited = 0; visited < catalog.slots && node; visited++) {
        Slice body = Block(catalog, node);
        if (body.size < 12) return;
        uint16_t count = (uint16_t)body.bytes[2] << 8 | body.bytes[3];
        if (count > (body.size - 12) / 8) return;
        if (!body.bytes[0] && !body.bytes[1]) {
            node = count ? Read32BE(body.bytes + 12) : 0;
            continue;
        }
        for (uint16_t i = 0; i < count; i++) {
            const uint8_t *pair = body.bytes + 12 + (size_t)i * 8;
            visit(Block(catalog, Read32BE(pair)), Block(catalog, Read32BE(pair + 4)));
        }
        node = Read32BE(body.bytes + 4);
    }
}

static NSColor *DecodeColor(Slice rendition, const char *name) {
    if (rendition.size < 184 || memcmp(rendition.bytes, "ISTC", 4)) return nil;
    size_t nameLength = strnlen((const char *)rendition.bytes + 40, 128);
    if (nameLength != strlen(name) || memcmp(rendition.bytes + 40, name, nameLength)) return nil;
    Slice color = Subslice(rendition, 184 + (size_t)Read32LE(rendition.bytes + 168), 48);
    if (!color.bytes || (memcmp(color.bytes, "RLOC", 4) && memcmp(color.bytes, "COLR", 4))) return nil;
    if (Read32LE(color.bytes + 12) != 4) return nil;
    double rgba[4];
    memcpy(rgba, color.bytes + 16, sizeof(rgba));
    for (NSUInteger i = 0; i < 4; i++) if (!isfinite(rgba[i])) return nil;
    return [NSColor colorWithCalibratedRed:rgba[0] green:rgba[1] blue:rgba[2] alpha:rgba[3]];
}

@implementation NSColor (PDNamedAssetColors)
+ (NSColor *)colorNamed:(NSString *)name bundle:(NSBundle *)bundle {
    const char *colorName = [name UTF8String];
    NSString *path = [(bundle ?: [NSBundle mainBundle]) pathForResource:@"Assets" ofType:@"car"];
    NSData *data = path ? [NSData dataWithContentsOfFile:path] : nil;
    Slice file = {[data bytes], [data length]};
    if (!colorName || file.size < 32 || memcmp(file.bytes, "BOMStore", 8)) return nil;
    Slice index = Subslice(file, Read32BE(file.bytes + 16), Read32BE(file.bytes + 20));
    Slice variables = Subslice(file, Read32BE(file.bytes + 24), Read32BE(file.bytes + 28));
    if (index.size < 4) return nil;
    Catalog catalog = {file, index, variables, Read32BE(index.bytes)};
    if (catalog.slots > (index.size - 4) / 8) return nil;

    const char *appearanceName = [[[NSApp effectiveAppearance] name] UTF8String];
    __block uint16_t appearance = 0;
    if (appearanceName) ReadTree(catalog, "APPEARANCEKEYS", ^(Slice value, Slice key) {
        size_t length = strlen(appearanceName);
        if (value.size < 2 || key.size < length || memcmp(key.bytes, appearanceName, length)) return;
        if (key.size > length && key.bytes[length] != 0) return;
        appearance = value.bytes[0] | (uint16_t)value.bytes[1] << 8;
    });

    NSUInteger appearanceOffset = NSNotFound;
    Slice format = NamedBlock(catalog, "KEYFORMAT");
    if (format.size >= 12) {
        uint32_t fields = Read32LE(format.bytes + 8);
        if (fields <= (format.size - 12) / 4) {
            for (uint32_t i = 0; i < fields; i++) {
                if (Read32LE(format.bytes + 12 + i * 4) == 7) { appearanceOffset = i * 2; break; }
            }
        }
    }
    __block NSColor *matched = nil, *fallback = nil;
    ReadTree(catalog, "RENDITIONS", ^(Slice value, Slice key) {
        NSColor *color = DecodeColor(value, colorName);
        if (!color) return;
        Slice variant = Subslice(key, appearanceOffset, 2);
        uint16_t rendAppearance = variant.bytes ? variant.bytes[0] | (uint16_t)variant.bytes[1] << 8 : 0;
        if (rendAppearance == appearance) matched = color;
        if (rendAppearance == 0) fallback = color;
    });
    return matched ?: fallback;
}
+ (NSColor *)colorNamed:(NSString *)name { return [self colorNamed:name bundle:nil]; }
@end
