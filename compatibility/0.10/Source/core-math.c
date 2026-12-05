#include <dlfcn.h>
#include <pthread.h>
#include <stdlib.h>

static pthread_once_t mathOnce = PTHREAD_ONCE_INIT;
static int (*clearExceptions)(int);
static int (*raiseExceptions)(int);
static double (*maximum)(double, double);
static double (*minimum)(double, double);
static double (*powerOfTwo)(double);
static double (*binaryLogarithm)(double);
static float (*splitFraction)(float, float *);
static float (*nextFloat)(float, float);

static void loadFloatingPointEnvironment(void)
{
    void *system = dlopen("/usr/lib/libSystem.B.dylib", RTLD_LAZY | RTLD_LOCAL | RTLD_FIRST);
    if (system != NULL) {
        clearExceptions = (int (*)(int))dlsym(system, "feclearexcept");
        raiseExceptions = (int (*)(int))dlsym(system, "feraiseexcept");
        maximum = (double (*)(double, double))dlsym(system, "fmax");
        minimum = (double (*)(double, double))dlsym(system, "fmin");
        powerOfTwo = (double (*)(double))dlsym(system, "exp2");
        binaryLogarithm = (double (*)(double))dlsym(system, "log2");
        splitFraction = (float (*)(float, float *))dlsym(system, "modff");
        nextFloat = (float (*)(float, float))dlsym(system, "nextafterf");
    }
    if (!clearExceptions || !raiseExceptions || !maximum || !minimum ||
        !powerOfTwo || !binaryLogarithm || !splitFraction || !nextFloat) {
        abort();
    }
}

int feclearexcept(int exceptions)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return clearExceptions(exceptions);
}

int feraiseexcept(int exceptions)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return raiseExceptions(exceptions);
}

double fmax(double left, double right)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return maximum(left, right);
}

double fmin(double left, double right)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return minimum(left, right);
}

double exp2(double exponent)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return powerOfTwo(exponent);
}

double log2(double argument)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return binaryLogarithm(argument);
}

float modff(float value, float *integer)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return splitFraction(value, integer);
}

float nextafterf(float start, float toward)
{
    pthread_once(&mathOnce, loadFloatingPointEnvironment);
    return nextFloat(start, toward);
}
