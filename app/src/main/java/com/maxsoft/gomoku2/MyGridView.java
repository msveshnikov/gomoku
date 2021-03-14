package com.maxsoft.gomoku2;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Point;
import android.util.AttributeSet;
import android.widget.GridView;

public class MyGridView extends GridView {
    private Paint paint;
    public Point[] line5;

    public MyGridView(Context context) {
        super(context);
        init(context);
    }

    public MyGridView(Context context, AttributeSet attrs) {
        super(context, attrs);
        init(context);
    }

    public MyGridView(Context context, AttributeSet attrs, int defStyle) {
        super(context, attrs, defStyle);
        init(context);
    }

    private void init(Context context) {
        paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        paint.setColor(Color.rgb(170, 120, 50));
    }

    @Override
    protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        int a = this.getWidth() / Gomoku.size;
        int b = this.getHeight() / Gomoku.size;
        if (Math.max(a, b) > 32)
            paint.setStrokeWidth(2);
        else
            paint.setStrokeWidth(1);
        for (int i = 0; i <= Gomoku.size; i++) {
            canvas.drawLine(i * a, 0, i * a, b * Gomoku.size, paint);
            canvas.drawLine(0, i * b, a * Gomoku.size, i * b, paint);
        }
        if (line5 != null) {
            paint.setColor(Color.rgb(255, 0, 20));
            paint.setStrokeWidth(6);
            canvas.drawLine(line5[0].x * a + a / 2, line5[0].y * b + b / 2, line5[1].x * a + a / 2, line5[1].y * b + b / 2, paint);
            paint.setColor(Color.rgb(170, 120, 50));
        }
    }
}