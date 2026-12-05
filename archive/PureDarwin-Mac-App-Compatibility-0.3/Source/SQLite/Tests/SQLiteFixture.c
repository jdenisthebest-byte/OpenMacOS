#include <sqlite3.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static int row(void *output,int n,char **value,char **keys) {
    (void)keys;
    if (n==1 && value && value[0]) *(int*)output += !strcmp(value[0],"verified");
    return 0;
}
static int execute(sqlite3 *db,const char *sql,int *count) {
    char *err=NULL;
    int rc=sqlite3_exec(db,sql,row,count,&err);
    if (rc!=SQLITE_OK) { fprintf(stderr,"SQLite error %d: %s\n",rc,err ? err : "unknown");sqlite3_free(err); }
    return rc;
}
int main(void) {
    const char *name="/tmp/pd-local-sqlite-fixture.db";
    sqlite3 *db=NULL;
    int count=0;
    unlink(name);
    if (sqlite3_open_v2(name,&db,SQLITE_OPEN_READWRITE|SQLITE_OPEN_CREATE,NULL) ||
        execute(db,"create table t (k integer primary key, v text); begin; insert into t values(1,'verified'); commit; begin; insert into t values(2,'wrong'); rollback;", &count) ||
        sqlite3_close(db)) return 1;
    if (sqlite3_open_v2(name,&db,SQLITE_OPEN_READONLY,NULL) ||
        execute(db,"select v from t where k=1", &count) || count!=1 ||
        execute(db,"select 'verified' where not exists (select 1 from t where k=2)",&count) ||
        count!=2 || sqlite3_close(db)) return 2;
    unlink(name);
    printf("PD_SQLITE_DYLIB_PASS %s persisted, reopened and rolled back a real file\n",sqlite3_libversion());
    return 0;
}
