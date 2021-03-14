package com.maxsoft.gomoku2;

import android.content.Context;
import android.media.MediaPlayer;

class Sound {
    private static MediaPlayer mp = null;

    /** Stop old song and start new one */
    public static void play(Context context, int resource) {
        stop(context);
        if (true) {
            mp = MediaPlayer.create(context, resource);
            mp.setLooping(false);
            mp.start();
        }
    }

    /** Stop the music */
    public static void stop(Context context) {
        if (mp != null) {
            mp.stop();
            mp.release();
            mp = null;
        }
    }
}