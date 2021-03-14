package com.maxsoft.gomoku2;

import android.app.Activity;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.view.Display;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewGroup.LayoutParams;
import android.widget.BaseAdapter;
import android.widget.GridView;
import android.widget.ImageView;

class Adapter extends BaseAdapter {
    private final Context mContext;
    private final Integer[] Figures = {R.drawable.empty, R.drawable.b1, R.drawable.b2, R.drawable.b3, R.drawable.b4,
            R.drawable.g1, R.drawable.g2, R.drawable.g3, R.drawable.g4,
            R.drawable.b5, R.drawable.b6, R.drawable.b7, R.drawable.b8,
            R.drawable.g5, R.drawable.g6, R.drawable.g7, R.drawable.g8};
    private final Bitmap[] bmFigures = new Bitmap[Figures.length];

    public Adapter(Context context) {
        mContext = context;
        Display display = ((Activity) context).getWindowManager().getDefaultDisplay();
        int width = Math.min(display.getWidth(), display.getHeight()) / Gomoku.size - 2;
        for (int i = 0; i < Figures.length; i++)
            //noinspection SuspiciousNameCombination
            bmFigures[i] = Bitmap.createScaledBitmap(BitmapFactory.decodeResource(context.getResources(), Figures[i]),
                    width, width, true);
    }

    @Override
    public int getCount() {
        return Gomoku.size * Gomoku.size;
    }

    @Override
    public Object getItem(int position) {
        return null;
    }

    @Override
    public long getItemId(int position) {
        return 0;
    }

    @Override
    public View getView(int position, View convertView, ViewGroup parent) {
        ImageView view;
        if (convertView == null) {
            view = new ImageView(mContext);
            view.setLayoutParams(new GridView.LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT));
            view.setScaleType(ImageView.ScaleType.CENTER);
            view.setPadding(1, 1, 1, 1);
        } else {
            view = (ImageView) convertView;
        }
        if ((position >= 0) && (position < Gomoku.size * Gomoku.size))
            setColor(view, Gomoku.board[position / Gomoku.size][position % Gomoku.size]);
        return view;
    }

    void setColor(ImageView view, int c) {
        if (c >= 0)
            view.setImageBitmap(bmFigures[0]);
        else
            view.setImageBitmap(bmFigures[-c+Gomoku.picOffset]);
    }
}