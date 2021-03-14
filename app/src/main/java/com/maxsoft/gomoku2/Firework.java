package com.maxsoft.gomoku2;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;

import java.util.Iterator;
import java.util.LinkedList;

class Hero {
    int x, y;
    boolean EndAct;

    Hero(int ax, int ay) {
        x = ax;
        y = ay;
        EndAct = false;
    }

    public void Act() {
    }
}

class Splinter extends Hero {
    private final int vx;
    private int vy;
    private final int Duration;
    private int Age;
    private final int Color;

    public Splinter(int initX, int initY, int initVX, int initVY, int aDuration) {
        super(initX, initY);
        vx = initVX;
        vy = initVY;
        Duration = aDuration;
        Age = 0;
        Color = math.random(256 * 256 * 256) + 0xff000000;
    }

    void Draw() {
        FireworkView.paint.setColor(Color);
        FireworkView.c.drawCircle(x, y, 3, FireworkView.paint);
    }

    void Erase() {
        FireworkView.paint.setColor(0);
        FireworkView.c.drawCircle(x, y, 3, FireworkView.paint);
    }

    @Override
    public void Act() {
        Age = Age + 1;
        if (Age < Duration) {
            Erase();
            if (FireworkView.gravity)
                vy = vy + 1;
            x = x + vx;
            y = y + vy;
            Draw();
        } else {
            EndAct = true;
            Erase();
        }
    }
}

class Explosive extends Hero {
    Explosive(int InitX, int InitY, int ray) {
        super(InitX, InitY);
        for (int i = 1; i <= ray; i++) {
            FireworkView.list.add(new Splinter(InitX, InitY, (int) Math.round(8 * Math.cos(2 * 3.14
                    * i / ray)), (int) Math.round(8 * Math.sin(2 * 3.14f * i / ray)), math
                    .random(10) + 10));
        }
    }

    @Override
    public void Act() {
        EndAct = true;
    }
}

class FireworkView extends View {
    private int Height;
    private int Width;
    static public final LinkedList<Hero> list = new LinkedList<Hero>();
    static public Paint paint;
    static public Canvas c;
    static public int power;
    static public boolean gravity;

    FireworkView(Context context) {
        super(context);
        paint = new Paint();
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        c = canvas;
        if (math.random(power) == 0)
            list.add(new Explosive(math.random(Width), math.random(Height), math.random(10) + 10));
        play();
        invalidate();
    }

    void play() {
        Iterator<Hero> it = list.iterator();
        while (it.hasNext()) {
            Hero h = it.next();
            h.Act();
            if (h.EndAct)
                it.remove();
        }
    }

    @Override
    protected void onSizeChanged(int w, int h, int oldw, int oldh) {
        super.onSizeChanged(w, h, oldw, oldh);
        Height = h;
        Width = w;
    }
}

public class Firework extends Activity {
    @Override
    public void onCreate(Bundle b) {
        super.onCreate(b);
        FireworkView.power = 1;
        FireworkView.gravity = true;
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN,
                WindowManager.LayoutParams.FLAG_FULLSCREEN);
        setContentView(new FireworkView(this));
    }

    @Override
    protected void onResume() {
        super.onResume();
        Sound.play(this, R.raw.congrats);
    }

    @Override
    protected void onPause() {
        super.onPause();
        Sound.stop(this);
    }

    @Override
    protected void onStop() {
        super.onStop();
        checkRate();
    }

    void checkRate() {
        Boolean rate = getPreferences(MODE_PRIVATE).getBoolean(Gomoku.PREF_RATE, false);
        if (!rate) {
            getPreferences(MODE_PRIVATE).edit().putBoolean(Gomoku.PREF_RATE, true).commit();
            Intent intent = new Intent(Firework.this, Rate.class);
            startActivity(intent);
        }
    }
}