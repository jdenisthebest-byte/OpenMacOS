#include <expat.h>
#include <stdio.h>
#include <string.h>

static void OpeningElement(void *data, const XML_Char *name, const XML_Char **attributes) {
    int *seen = data;
    if (strcmp(name, "urn:darwin|test") == 0 && attributes[0] && attributes[1] &&
        strcmp(attributes[0], "kind") == 0 && strcmp(attributes[1], "compatibility") == 0) *seen = 1;
}

int main(void) {
    XML_Parser parser = XML_ParserCreateNS(NULL, '|');
    if (!parser) return 1;
    int seen = 0;
    XML_SetUserData(parser, &seen);
    XML_SetStartElementHandler(parser, OpeningElement);
    const char valid[] = "<test xmlns=\"urn:darwin\" kind=\"compatibility\"/>";
    int success = XML_Parse(parser, valid, sizeof(valid) - 1, XML_TRUE) == XML_STATUS_OK && seen;
    if (!XML_ParserReset(parser, NULL)) success = 0;
    const char invalid[] = "<test></wrong>";
    success = success && XML_Parse(parser, invalid, sizeof(invalid) - 1, XML_TRUE) == XML_STATUS_ERROR &&
              XML_GetErrorCode(parser) == XML_ERROR_TAG_MISMATCH;
    XML_ParserFree(parser);
    puts(success ? "PD_EXPAT_PASS XML namespace, attribute, and mismatched-tag handling" : "PD_EXPAT_FAIL parser fixture");
    return success ? 0 : 1;
}
