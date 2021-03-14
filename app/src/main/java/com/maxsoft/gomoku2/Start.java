package com.maxsoft.gomoku2;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.Dialog;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.DisplayMetrics;
import android.view.View;
import android.view.View.OnClickListener;
import android.view.Window;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.SeekBar;
import android.widget.TextView;

import com.google.analytics.tracking.android.EasyTracker;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.InterstitialAd;

public class Start extends Activity {


    public static InterstitialAd interstitial;

    public void onScoresClicked(View view) {
        AlertDialog.Builder ad = new AlertDialog.Builder(this);
        ad.setTitle(getString(R.string.about_label));
        ad.setMessage(getString(R.string.about_cont));
        ad.show();
    }

    @Override
    public void onCreate(Bundle savedInstanceState) {
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN, WindowManager.LayoutParams.FLAG_FULLSCREEN);
        super.onCreate(savedInstanceState);
        try {
            interstitial = new InterstitialAd(this);
            interstitial.setAdUnitId(getString(R.string.admob_publisher_int_id));
            AdRequest adr = new AdRequest.Builder().addTestDevice(AdRequest.DEVICE_ID_EMULATOR).build();
            interstitial.loadAd(adr);
        } catch (OutOfMemoryError e) {
        }
        setContentView(R.layout.start);
    }

    double screenInches() {
        DisplayMetrics dm = new DisplayMetrics();
        getWindowManager().getDefaultDisplay().getMetrics(dm);
        int width = dm.widthPixels;
        int height = dm.heightPixels;
        int dens = dm.densityDpi;
        double wi = (double) width / (double) dens;
        double hi = (double) height / (double) dens;
        double x = Math.pow(wi, 2);
        double y = Math.pow(hi, 2);
        return Math.sqrt(x + y);
    }

    @Override
    protected Dialog onCreateDialog(int id) {
        final Dialog d = new Dialog(this);
        d.setTitle(getString(R.string.selsize));
        d.setContentView(R.layout.mode);
        Button bStart = (Button) d.findViewById(R.id.startButton);
        final SeekBar mSizeBar = (SeekBar) d.findViewById(R.id.sizeBar);
        final TextView mSizeText = (TextView) d.findViewById(R.id.sizetext);
        final SeekBar mSkillBar = (SeekBar) d.findViewById(R.id.skillBar);
        final TextView mSkillText = (TextView) d.findViewById(R.id.skilltext);
        bStart.setOnClickListener(new OnClickListener() {
            @Override
            public void onClick(View v) {
                Gomoku.size = mSizeBar.getProgress() + 12;
                Gomoku.skill = mSkillBar.getProgress();
                startGame(Gomoku.MODE_ANDROID);
                d.dismiss();
            }
        });
        mSizeBar.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener() {
            @Override
            public void onStopTrackingTouch(SeekBar seekBar) {
            }

            @Override
            public void onStartTrackingTouch(SeekBar seekBar) {
            }

            @Override
            public void onProgressChanged(SeekBar seekBar, int progress, boolean fromUser) {
                mSizeText.setText(Integer.toString(progress + 12));
            }
        });
        mSkillBar.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener() {
            @Override
            public void onStopTrackingTouch(SeekBar seekBar) {
            }

            @Override
            public void onStartTrackingTouch(SeekBar seekBar) {
            }

            @Override
            public void onProgressChanged(SeekBar seekBar, int progress, boolean fromUser) {
                String s="";
                switch (progress) {
                    case 0:
                        s=getString(R.string.easy);
                        break;
                    case 1:
                        s=getString(R.string.medium);
                        break;
                    case 2:
                        s=getString(R.string.hard);
                        break;
                }
                mSkillText.setText(s);
            }
        });
        if (screenInches() > 6)
            mSizeBar.setProgress(4);
        return d;
    }

    @Override
    protected void onStart() {
        super.onStart();
        EasyTracker.getInstance(this).activityStart(this);
        if (interstitial != null)
            interstitial.show();
    }

    @Override
    protected void onStop() {
        super.onStop();
        EasyTracker.getInstance(this).activityStop(this); // Add this method.
    }


    private void startGame(int m) {
        Gomoku.mode = m; //FIXME
        Intent intent = new Intent(Start.this, Gomoku.class);
        startActivity(intent);
    }


    public void onAndroidClicked(View view) {
        showDialog(1);
    }

    public void onHumanClicked(View view) {
        Gomoku.size = 12;
        startGame(Gomoku.MODE_MULTI);
    }

    public void onMaxsoftClicked(View view) {
        try {
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setData(Uri.parse("market://search?q=pub:MaxSoft"));
            startActivity(intent);
        } catch (Exception e) {
        }
    }
}
