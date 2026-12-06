package de.robv.android.xposed;

public abstract class XC_MethodHook {
    public static class Unhook {
        public void unhook() {}
    }

    public static final class MethodHookParam {
        public Object[] args;
        public Object thisObject;

        public void setResult(Object result) {}
        public Object getResult() { return null; }
        public void setThrowable(Throwable throwable) {}
    }

    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {}
    protected void afterHookedMethod(MethodHookParam param) throws Throwable {}
}
