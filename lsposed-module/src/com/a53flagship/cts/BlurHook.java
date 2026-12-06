package com.a53flagship.cts;

import android.graphics.RenderEffect;
import android.graphics.Shader;
import android.os.SystemClock;
import android.view.SurfaceControl;
import android.view.WindowManager;

import java.lang.reflect.Field;

import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XSharedPreferences;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

public final class BlurHook {
    private static final String TAG = "[A53Blur] ";
    static final String PREFS_PKG = "com.a53flagship.cts";
    static final String PREFS_NAME = "a53_blur_prefs";
    static final String KEY_BLUR_PERCENT = "blur_percent";
    static final int DEFAULT_PERCENT = 50;
    private static final long RELOAD_INTERVAL_MS = 1500L;

    private static volatile XSharedPreferences sPrefs;
    private static volatile long sLastReloadMs;
    private static volatile int sCachedPercent = DEFAULT_PERCENT;
    private static volatile Field sRadiusField;
    private static volatile boolean sRadiusFieldResolved;

    private BlurHook() {}

    public static void init(XC_LoadPackage.LoadPackageParam lpparam) {
        int current = getBlurPercent();

        try {
            XposedHelpers.findAndHookMethod(
                    "android.view.SemBlurInfo$Builder",
                    lpparam.classLoader,
                    "build",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) {
                            Object info = param.getResult();
                            if (info == null) {
                                return;
                            }
                            Field field = getRadiusField(info.getClass());
                            if (field == null) {
                                return;
                            }
                            try {
                                int r = field.getInt(info);
                                if (r > 0) {
                                    int scaled = scaleInt(r, 110);
                                    if (scaled != r) {
                                        field.setInt(info, scaled);
                                    }
                                }
                            } catch (Throwable ignored) {
                            }
                        }
                    });
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking SemBlurInfo$Builder.build: " + t);
        }

        try {
            XposedHelpers.findAndHookMethod(
                    "android.view.SurfaceControl$Transaction",
                    lpparam.classLoader,
                    "setBackgroundBlurRadius",
                    SurfaceControl.class,
                    int.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) {
                            if (param.args != null && param.args.length >= 2
                                    && param.args[1] instanceof Integer) {
                                int r = (Integer) param.args[1];
                                if (r > 0) {
                                    param.args[1] = scaleInt(r, 65);
                                }
                            }
                        }
                    });
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking SurfaceControl$Transaction.setBackgroundBlurRadius: " + t);
        }

        try {
            XposedHelpers.findAndHookMethod(
                    WindowManager.LayoutParams.class,
                    "setBlurBehindRadius",
                    int.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) {
                            if (param.args != null && param.args.length >= 1
                                    && param.args[0] instanceof Integer) {
                                int r = (Integer) param.args[0];
                                if (r > 0) {
                                    param.args[0] = scaleInt(r, 65);
                                }
                            }
                        }
                    });
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking LayoutParams.setBlurBehindRadius: " + t);
        }

        XC_MethodHook renderEffectHook = new XC_MethodHook() {
            @Override
            protected void beforeHookedMethod(MethodHookParam param) {
                if (param.args == null || param.args.length < 2
                        || !(param.args[0] instanceof Float)
                        || !(param.args[1] instanceof Float)) {
                    return;
                }
                float rx = (Float) param.args[0];
                float ry = (Float) param.args[1];
                if (rx < 8f && ry < 8f) {
                    return;
                }
                if (rx > 0f) {
                    param.args[0] = scaleFloat(rx, 65f);
                }
                if (ry > 0f) {
                    param.args[1] = scaleFloat(ry, 65f);
                }
            }
        };

        hookRenderEffect(renderEffectHook, float.class, float.class, Shader.TileMode.class);
        hookRenderEffect(renderEffectHook, float.class, float.class, RenderEffect.class, Shader.TileMode.class);

        XposedBridge.log(TAG + "Hooks installed in " + lpparam.packageName + " (default=" + current + "%)");
    }

    private static void hookRenderEffect(XC_MethodHook callback, Class<?>... argTypes) {
        try {
            Object[] paramsAndCallback = new Object[argTypes.length + 1];
            System.arraycopy(argTypes, 0, paramsAndCallback, 0, argTypes.length);
            paramsAndCallback[argTypes.length] = callback;
            XposedHelpers.findAndHookMethod(RenderEffect.class, "createBlurEffect", paramsAndCallback);
        } catch (Throwable t) {
            XposedBridge.log(TAG + "Error hooking RenderEffect.createBlurEffect: " + t);
        }
    }

    private static Field getRadiusField(Class<?> cls) {
        if (sRadiusFieldResolved) {
            return sRadiusField;
        }
        Field found = findField(cls, "mBlurRadius");
        if (found == null) {
            found = findField(cls, "mRadius");
        }
        if (found != null) {
            found.setAccessible(true);
        }
        sRadiusField = found;
        sRadiusFieldResolved = true;
        return found;
    }

    private static Field findField(Class<?> cls, String name) {
        Class<?> cur = cls;
        while (cur != null && cur != Object.class) {
            try {
                return cur.getDeclaredField(name);
            } catch (NoSuchFieldException ignored) {
                cur = cur.getSuperclass();
            }
        }
        return null;
    }

    private static int getBlurPercent() {
        long now = SystemClock.uptimeMillis();
        if (sPrefs == null) {
            try {
                XSharedPreferences prefs = new XSharedPreferences(PREFS_PKG, PREFS_NAME);
                prefs.makeWorldReadable();
                prefs.reload();
                sPrefs = prefs;
                sLastReloadMs = now;
                sCachedPercent = clampPercent(prefs.getInt(KEY_BLUR_PERCENT, DEFAULT_PERCENT));
            } catch (Throwable ignored) {
                sCachedPercent = DEFAULT_PERCENT;
                sLastReloadMs = now;
            }
            return sCachedPercent;
        }

        if (now - sLastReloadMs >= RELOAD_INTERVAL_MS) {
            sLastReloadMs = now;
            try {
                if (sPrefs.hasFileChanged()) {
                    sPrefs.reload();
                    sCachedPercent = clampPercent(sPrefs.getInt(KEY_BLUR_PERCENT, DEFAULT_PERCENT));
                }
            } catch (Throwable ignored) {
            }
        }
        return sCachedPercent;
    }

    private static int clampPercent(int value) {
        if (value < 10) {
            return 10;
        }
        if (value > 100) {
            return 100;
        }
        return value;
    }

    private static int scaleInt(int radius, int capAt50) {
        int percent = getBlurPercent();
        if (radius <= 0 || percent >= 100) {
            return radius;
        }
        int scaled = Math.max(1, Math.round(radius * (percent / 100f)));
        int cap = Math.max(1, Math.round(capAt50 * (percent / 50f)));
        return Math.min(scaled, cap);
    }

    private static float scaleFloat(float radius, float capAt50) {
        int percent = getBlurPercent();
        if (radius <= 0f || percent >= 100) {
            return radius;
        }
        float scaled = Math.max(1f, radius * (percent / 100f));
        float cap = Math.max(1f, capAt50 * (percent / 50f));
        return Math.min(scaled, cap);
    }
}
