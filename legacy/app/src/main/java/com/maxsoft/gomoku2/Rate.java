package com.maxsoft.gomoku2;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;
import android.view.View.OnClickListener;

public class Rate extends Activity implements OnClickListener {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.rate);
        findViewById(R.id.yes).setOnClickListener(this);
        findViewById(R.id.no).setOnClickListener(this);
    }

    @Override
    public void onClick(View v) {
        switch (v.getId()) {
        case R.id.yes:
            Intent goToMarket = new Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=com.maxsoft.gomoku2"));
            try {
                startActivity(goToMarket);
            } catch (Exception e) {
            }
            finish();
            break;
        case R.id.no:
            finish();
            break;
        }
    }
}
