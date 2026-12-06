package com.a53flagship.cts;

import android.content.Context;
import android.content.res.Resources;

import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

public class CtsHook implements IXposedHookLoadPackage {
    private static final String TAG = "[A53CTS] ";
    private static final String TARGET_PKG = "com.google.android.googlequicksearchbox";
    private static final int FALLBACK_RES_ID = 0x0104032b;

    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) {
        if ("com.android.systemui".equals(lpparam.packageName)
                || "com.sec.android.app.launcher".equals(lpparam.packageName)) {
            BlurHook.init(lpparam);
            return;
        }

        if (!"android".equals(lpparam.packageName)) {
            return;
        }

        int id = 0;
        try {
            id = Resources.getSystem().getIdentifier(
                    "config_defaultContextualSearchPackageName", "string", "android");
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error resolving identifier: " + t);
        }
        final int resId = (id != 0) ? id : FALLBACK_RES_ID;

        XC_MethodHook resourceHook = new XC_MethodHook() {
            @Override
            protected void beforeHookedMethod(MethodHookParam param) {
                if (param.args != null && param.args.length > 0
                        && param.args[0] instanceof Integer
                        && ((Integer) param.args[0]) == resId) {
                    param.setResult(TARGET_PKG);
                }
            }
        };

        hookResourcesLookup("getString", resourceHook, int.class);
        hookResourcesLookup("getText", resourceHook, int.class);
        hookResourcesLookup("getText", resourceHook, int.class, CharSequence.class);

        try {
            XposedHelpers.findAndHookMethod(
                    "com.android.server.SystemServer",
                    lpparam.classLoader,
                    "deviceHasConfigString",
                    Context.class,
                    int.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) {
                            if (param.args != null && param.args.length > 1
                                    && param.args[1] instanceof Integer
                                    && ((Integer) param.args[1]) == resId) {
                                param.setResult(Boolean.TRUE);
                            }
                        }
                    });
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking SystemServer.deviceHasConfigString: " + t);
        }

        try {
            XposedHelpers.findAndHookMethod(
                    "com.android.server.contextualsearch.ContextualSearchManagerService",
                    lpparam.classLoader,
                    "getContextualSearchPackageName",
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) {
                            param.setResult(TARGET_PKG);
                        }
                    });
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking ContextualSearchManagerService: " + t);
        }

        XposedBridge.log(TAG + "ContextualSearchManagerService hooks installed (resId=0x"
                + Integer.toHexString(resId) + ")");
    }

    private static void hookResourcesLookup(
            String methodName, XC_MethodHook callback, Class<?>... argTypes) {
        try {
            Object[] paramsAndCallback = new Object[argTypes.length + 1];
            System.arraycopy(argTypes, 0, paramsAndCallback, 0, argTypes.length);
            paramsAndCallback[argTypes.length] = callback;
            XposedHelpers.findAndHookMethod(Resources.class, methodName, paramsAndCallback);
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking Resources." + methodName + ": " + t);
        }
    }
}
