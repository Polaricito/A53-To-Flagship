package com.a53flagship.cts;

import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public class MainActivity extends Activity {
    private static final int[] PRESETS = {35, 50, 70, 100};
    private static final String[] PRESET_LABELS = {
            "35% — Ultra Light (Max Smoothness)",
            "50% — Soft (Recommended)",
            "70% — Balanced",
            "100% — Stock (No Reduction)"
    };

    private static final int COLOR_BG = Color.parseColor("#121212");
    private static final int COLOR_CARD = Color.parseColor("#1E1E1E");
    private static final int COLOR_CARD_BORDER = Color.parseColor("#2E2E2E");
    private static final int COLOR_ACCENT = Color.parseColor("#8AB4F8");
    private static final int COLOR_ACCENT_BG = Color.parseColor("#20344E");
    private static final int COLOR_WARN_BG = Color.parseColor("#332611");
    private static final int COLOR_WARN_BORDER = Color.parseColor("#F59E0B");
    private static final int COLOR_OK_BG = Color.parseColor("#152E22");
    private static final int COLOR_OK_BORDER = Color.parseColor("#34D399");
    private static final int COLOR_TEXT = Color.parseColor("#FFFFFF");
    private static final int COLOR_MUTED = Color.parseColor("#B0B0B0");

    private SharedPreferences prefs;
    private TextView activeLevelView;
    private TextView feedbackView;
    private final Button[] presetButtons = new Button[PRESETS.length];

    @Override
    @SuppressWarnings("deprecation")
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        boolean worldReadableOk = true;
        try {
            prefs = getSharedPreferences(BlurHook.PREFS_NAME, Context.MODE_WORLD_READABLE);
        } catch (SecurityException e) {
            worldReadableOk = false;
            prefs = getSharedPreferences(BlurHook.PREFS_NAME, Context.MODE_PRIVATE);
        }

        int currentPercent = prefs.getInt(BlurHook.KEY_BLUR_PERCENT, BlurHook.DEFAULT_PERCENT);

        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(COLOR_BG);
        scroll.setFillViewport(true);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int pad = dp(20);
        root.setPadding(pad, dp(40), pad, dp(28));
        scroll.addView(root);

        TextView title = new TextView(this);
        title.setText("A53 Flagship Tweaks");
        title.setTextColor(COLOR_TEXT);
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 24);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        root.addView(title);

        TextView subtitle = new TextView(this);
        subtitle.setText("Circle to Search + Lite Live Blur");
        subtitle.setTextColor(COLOR_ACCENT);
        subtitle.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
        subtitle.setPadding(0, dp(4), 0, dp(16));
        root.addView(subtitle);

        // Vector XSharedPreferences status banner
        LinearLayout statusCard = makeCard(
                worldReadableOk ? COLOR_OK_BG : COLOR_WARN_BG,
                worldReadableOk ? COLOR_OK_BORDER : COLOR_WARN_BORDER);
        TextView statusBadge = new TextView(this);
        statusBadge.setTextColor(worldReadableOk ? COLOR_OK_BORDER : COLOR_WARN_BORDER);
        statusBadge.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13);
        statusBadge.setTypeface(Typeface.DEFAULT_BOLD);
        statusBadge.setText(worldReadableOk
                ? "Vector XSharedPreferences active"
                : "Module not active in Vector");
        statusCard.addView(statusBadge);

        TextView statusDesc = new TextView(this);
        statusDesc.setTextColor(COLOR_MUTED);
        statusDesc.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        statusDesc.setPadding(0, dp(4), 0, 0);
        statusDesc.setText(worldReadableOk
                ? "Shared preferences are ready for live updates in System UI and One UI Home."
                : "Enable this module in Vector and check all 3 scopes to share blur intensity live.");
        statusCard.addView(statusDesc);
        root.addView(statusCard);

        // Active preset card
        LinearLayout presetCard = makeCard(COLOR_CARD, COLOR_CARD_BORDER);
        TextView sectionLabel = new TextView(this);
        sectionLabel.setText("Live Blur Intensity (Kawase2)");
        sectionLabel.setTextColor(COLOR_TEXT);
        sectionLabel.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
        sectionLabel.setTypeface(Typeface.DEFAULT_BOLD);
        presetCard.addView(sectionLabel);

        activeLevelView = new TextView(this);
        activeLevelView.setTextColor(COLOR_ACCENT);
        activeLevelView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
        activeLevelView.setPadding(0, dp(4), 0, dp(14));
        presetCard.addView(activeLevelView);

        for (int i = 0; i < PRESETS.length; i++) {
            final int pct = PRESETS[i];
            Button btn = new Button(this);
            btn.setText(PRESET_LABELS[i]);
            btn.setAllCaps(false);
            btn.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
            btn.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
            btn.setPadding(dp(16), dp(14), dp(16), dp(14));

            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT);
            if (i < PRESETS.length - 1) {
                lp.bottomMargin = dp(10);
            }
            btn.setLayoutParams(lp);

            btn.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    applyPreset(pct);
                }
            });
            presetButtons[i] = btn;
            presetCard.addView(btn);
        }

        feedbackView = new TextView(this);
        feedbackView.setTextColor(COLOR_MUTED);
        feedbackView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        feedbackView.setPadding(0, dp(12), 0, 0);
        feedbackView.setText("The active preset applies automatically to upcoming animations and views.");
        presetCard.addView(feedbackView);
        root.addView(presetCard);

        // Footer card with required Vector scopes
        LinearLayout scopeCard = makeCard(COLOR_CARD, COLOR_CARD_BORDER);
        TextView scopeTitle = new TextView(this);
        scopeTitle.setText("Required Vector / LSPosed Scopes");
        scopeTitle.setTextColor(COLOR_TEXT);
        scopeTitle.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
        scopeTitle.setTypeface(Typeface.DEFAULT_BOLD);
        scopeCard.addView(scopeTitle);

        TextView scopeBody = new TextView(this);
        scopeBody.setTextColor(COLOR_MUTED);
        scopeBody.setTextSize(TypedValue.COMPLEX_UNIT_SP, 12);
        scopeBody.setPadding(0, dp(6), 0, 0);
        scopeBody.setText(
                "• System Framework (android) — Circle to Search\n"
                        + "• System UI (com.android.systemui) — Quick Panel, Lockscreen & Volume\n"
                        + "• One UI Home (com.sec.android.app.launcher) — Folders, Edge Panel & App Launch");
        scopeCard.addView(scopeBody);
        root.addView(scopeCard);

        setContentView(scroll);
        refreshSelection(currentPercent);
    }

    private void applyPreset(int percent) {
        boolean saved = prefs.edit().putInt(BlurHook.KEY_BLUR_PERCENT, percent).commit();
        refreshSelection(percent);
        feedbackView.setText(saved
                ? "Saved (" + percent + "%). Applies to upcoming animations; lock and unlock the screen to refresh cached views."
                : "Failed to save preference.");
    }

    private void refreshSelection(int activePercent) {
        activeLevelView.setText("Active level: " + activePercent + "%");
        for (int i = 0; i < PRESETS.length; i++) {
            boolean selected = (PRESETS[i] == activePercent);
            Button btn = presetButtons[i];
            btn.setTextColor(selected ? COLOR_ACCENT : COLOR_TEXT);
            btn.setTypeface(selected ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
            GradientDrawable bg = new GradientDrawable();
            bg.setCornerRadius(dp(12));
            bg.setColor(selected ? COLOR_ACCENT_BG : COLOR_BG);
            bg.setStroke(dp(selected ? 2 : 1), selected ? COLOR_ACCENT : COLOR_CARD_BORDER);
            btn.setBackground(bg);
        }
    }

    private LinearLayout makeCard(int bgColor, int strokeColor) {
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        int p = dp(16);
        card.setPadding(p, p, p, p);

        GradientDrawable bg = new GradientDrawable();
        bg.setCornerRadius(dp(16));
        bg.setColor(bgColor);
        bg.setStroke(dp(1), strokeColor);
        card.setBackground(bg);

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(14);
        card.setLayoutParams(lp);
        return card;
    }

    private int dp(int value) {
        return Math.round(TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, value, getResources().getDisplayMetrics()));
    }
}
