package com.maxsoft.gomoku2;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Point;
import android.media.AudioManager;
import android.os.Bundle;
import android.os.Handler;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.widget.AdapterView;
import android.widget.AdapterView.OnItemClickListener;
import android.widget.TextView;
import android.widget.Toast;

import com.google.analytics.tracking.android.EasyTracker;
import com.google.android.gms.ads.AdView;
import com.google.android.gms.games.Games;
import com.google.android.gms.games.GamesActivityResultCodes;
import com.google.android.gms.games.GamesStatusCodes;
import com.google.android.gms.games.multiplayer.Invitation;
import com.google.android.gms.games.multiplayer.Multiplayer;
import com.google.android.gms.games.multiplayer.OnInvitationReceivedListener;
import com.google.android.gms.games.multiplayer.Participant;
import com.google.android.gms.games.multiplayer.realtime.RealTimeMessage;
import com.google.android.gms.games.multiplayer.realtime.RealTimeMessageReceivedListener;
import com.google.android.gms.games.multiplayer.realtime.Room;
import com.google.android.gms.games.multiplayer.realtime.RoomConfig;
import com.google.android.gms.games.multiplayer.realtime.RoomStatusUpdateListener;
import com.google.android.gms.games.multiplayer.realtime.RoomUpdateListener;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Map.Entry;
import java.util.Random;
import java.util.TreeMap;

public class Gomoku extends BaseGameActivity implements RealTimeMessageReceivedListener,
        RoomStatusUpdateListener, RoomUpdateListener, View.OnClickListener, OnInvitationReceivedListener {

    public static final String PREF_RATE = "rate";
    static public final Random random = new Random();
    public static final byte HUMAN = -1;
    public static final byte COMP = -2;
    public static final byte DRAW = -3;
    static final int MODE_ANDROID = 1;
    static final int MODE_MULTI = 2;
    // Request codes for the UIs that we show with startActivityForResult:
    // request codes we use when invoking an external activity
    private final static int RC_UNUSED = 5001;
    private final static int RC_SELECT_PLAYERS = 10000;
    private final static int RC_INVITATION_INBOX = 10001;
    private final static int RC_WAITING_ROOM = 10002;
    private final static int[] CLICKABLES = {
            R.id.button_accept_popup_invitation, R.id.button_invite_players,
            R.id.button_quick_game, R.id.button_see_invitations, R.id.button_sign_in,
            R.id.button_sign_out, R.id.button_leaderboard, R.id.button_achive
    };
    private final static int[] SCREENS = {
            R.id.screen_game, R.id.screen_main, R.id.screen_sign_in,
            R.id.screen_wait
    };
    private static final boolean weight_4_when_blocked = true;
    private static final boolean defence_first = true;
    private static final String PREF_SCORE = "score";
    private static final String PREF_SCORE_AND = "score_android";
    public static int mode;
    static public int[][] board = new int[20][20];
    static int size = 12;
    static int skill = 0;
    static int picOffset = 8;
    private static int score, score_android;
    private final Handler mHandler = new Handler();
    // Room ID where the currently active game is taking place; null if we're
    // not playing.
    private String mRoomId = null;
    // The participants in the currently active game
    private ArrayList<Participant> mParticipants = null;
    // My participant ID in the currently active game
    private String mMyId = null;
    // If non-null, this is the id of the invitation we received via the
    // invitation listener
    private String mIncomingInvitationId = null;
    private int mCurScreen = -1;
    private boolean myTurn = true;
    private MyGridView mBallGrid;
    private Adapter mAdapter;
    private AdView adView;
    private int winner = 0;
    private View win1, win2, lose1, lose2, draw;
    private View oppoturn, yourturn;
    private long startTime;
    private boolean oppoReady;

    public static int[][] clone(int[][] b) {
        int[][] a = b.clone();
        for (int i = 0; i < b.length; i++)
            a[i] = b[i].clone();
        return a;
    }

    public static byte[][] clone(byte[][] b) {
        byte[][] a = b.clone();
        for (int i = 0; i < b.length; i++)
            a[i] = b[i].clone();
        return a;
    }

    void cellPressed(final int x, final int y) {
        if (winner == HUMAN) firework();
        if (winner != 0) {
            finish();
            return;
        }

        if (board[x][y] < 0)
            Sound.play(this, R.raw.noway);
        else {
            if (!myTurn) return;
            if (mode == MODE_MULTI && !oppoReady) return;
            drawFigure(x, y, -1 - math.random(4));
            myTurn = false;
            setTurn();
            if (mode == MODE_ANDROID) {
                if (!checkWin())
                    mHandler.postDelayed(new Runnable() {
                        @Override
                        public void run() {
                            genMove();
                        }
                    }, 300);
            } else {
                checkWin();
                BroadcastMove((byte) x, (byte) y);
            }
        }
    }

    void drawFigure(int x, int y, int c) {
        if (c < -4) Sound.play(this, R.raw.tap);
        else Sound.play(this, R.raw.crumpled);
        board[x][y] = c;
        updateBoard();
    }

    int rateCenter(int q) {
        // The param Q is rated for how close it is to the
        // centre (or middle) of MaxQ.
        return Gomoku.size / 2 - Math.abs(q - Gomoku.size / 2);
    }

    Counts countDirection(int x, int y, int dx, int dy) {
        Counts c = new Counts();
        // count the X and O pieces before the current cell
        for (int n = 1; n <= 4; n++) {
            if ((x + dx * n < Gomoku.size) && (x + dx * n >= 0) && (y + dy * n < Gomoku.size) && (y + dy * n >= 0)) {
                if (board[x + dx * n][y + dy * n] < -4) {
                    if (c.count[0] == 0)
                    // we have not found X pieces so keep counting O's
                    {
                        // only count it if we have not first found a blank cell
                        if (c.free_count == 0)
                            c.count[1]++;
                    } else
                        // we found an O after an X, so stop
                        break;
                } else if (board[x + dx * n][y + dy * n] < 0) {
                    if (c.count[1] == 0)
                    // we have not found O pieces so keep counting X's
                    {
                        // only count it if we have not first found a blank cell
                        if (c.free_count == 0)
                            c.count[0]++;
                    } else
                        // we found an X after an O, so stop
                        break;
                } else if (board[x + dx * n][y + dy * n] >= 0)
                    // count the blank cells
                    c.free_count++;
            } else
                break;
            // hit border
        }
        return c;
    }

    void checkBlanks(int x, int y, int dx, int dy) {
        int count, extra;
        int freecount;
        // array index is 0 for X, or 1 for O
        int[] total = new int[2];
        Counts before, after;
        before = countDirection(x, y, -dx, -dy);
        after = countDirection(x, y, dx, dy);
        extra = 0;
        total[0] = before.count[0] + after.count[0];
        total[1] = before.count[1] + after.count[1];
        count = total[0] + total[1];
        // limit count to a max of 4.
        if (count > 4)
            count = 4;
        if (count == 0)
            return;
        if ((total[0] >= 4) || (total[1] >= 4)) {
            if (total[0] >= 4)
                extra = -90;
            if (total[1] >= 4)
                extra = 90;
        } else {
            for (int index = 0; index <= 1; index++) {
                if ((before.count[index] > 0) || (after.count[index] > 0)) {
                    freecount = before.free_count;
                    if ((after.count[index] >= 0) || (after.count[1 - index] == 0))
                        freecount = freecount + after.free_count;
                    if (total[index] + freecount >= 5) {
                        // extra must be +/- 90 since value
                        // needs to be > than double max value
                        // returned by Rate_closeness_to_centre (16)
                        // and > than 4 * 20 (used below).
                        if (index == 1)
                            // defense first
                            extra = extra - 90;
                        else
                            // offense second
                            extra = extra + 90;
                    } else if (total[index] + freecount >= 4) {
                        // extra must be +/- 20 since value
                        // needs to be > than max value
                        // returned by Rate_closeness_to_centre (16)
                        if (index == 1)
                            // defense first
                            extra = extra - 20;
                        else
                            // offense second
                            extra = extra + 20;
                    } else {
                        // not a good move!!!
                        if (!weight_4_when_blocked)
                            // get out and don't change the weight
                            return;
                    }
                }
            }
            if (!defence_first)
                extra = -1 * extra;
        }
        board[x][y] = (int) Math.round(board[x][y] + Math.pow((count + 1), 8) + extra);
    }

    void rateCell(int x, int y) {
        checkBlanks(x, y, 1, 0);
        checkBlanks(x, y, -1, 0);
        checkBlanks(x, y, 0, 1);
        checkBlanks(x, y, 0, -1);
        checkBlanks(x, y, 1, 1);
        checkBlanks(x, y, -1, -1);
        checkBlanks(x, y, 1, -1);
        checkBlanks(x, y, -1, 1);
    }

    void countLine(int x, int y, int x_delta, int y_delta) {
        int q, x_count, o_count;
        x_count = 0;
        o_count = 0;
        // count the X and O pieces before the current cell
        for (q = 0; q <= 4; q++) {
            if ((x + x_delta * q < Gomoku.size) && (x + x_delta * q >= 0) && (y + y_delta * q < Gomoku.size)
                    && (y + y_delta * q >= 0)) {
                int c = board[x + x_delta * q][y + y_delta * q];
                if ((c < -4) && (c > -9) && (x_count == 0))
                    o_count++;
                else if ((c < 0) && (c >= -4) && (o_count == 0))
                    x_count++;
                else
                    break;
            } else
                break;
        }
        if (x_count >= 5)
            winner = HUMAN;
        if (o_count >= 5)
            winner = COMP;
        if (winner != 0) {
            Point[] line = {new Point(), new Point()};
            line[0].y = x;
            line[0].x = y;
            line[1].y = x + x_delta * 4;
            line[1].x = y + y_delta * 4;
            mBallGrid.line5 = line;
        }
    }

    boolean checkWin() {
        for (int x = 0; x < Gomoku.size; x++)
            for (int y = 0; y < Gomoku.size; y++)
                if (board[x][y] < 0) {
                    if (winner != 0)
                        break;
                    countLine(x, y, 1, 0);
                    if (winner != 0)
                        break;
                    countLine(x, y, 0, 1);
                    if (winner != 0)
                        break;
                    countLine(x, y, 1, 1);
                    if (winner != 0)
                        break;
                    countLine(x, y, 1, -1);
                }
        if (winner != 0) {
            //if (mode == MODE_MULTI) leaveRoom();
            finishGame();
        }
        return winner != 0;
    }

    void weightMoves() {
        int x, y;
        for (x = 0; x < Gomoku.size; x++)
            for (y = 0; y < Gomoku.size; y++) {
                if (board[x][y] >= 0) {
                    // set weight to X rating
                    board[x][y] = rateCenter(x) + 100;
                    // then add on Y rating
                    board[x][y] += rateCenter(y);
                    rateCell(x, y);
                }
            }
    }

    private void findViews() {
        mBallGrid = (MyGridView) findViewById(R.id.ball_grid);
        adView = (AdView) findViewById(R.id.adView);
        win1 = findViewById(R.id.win1);
        win2 = findViewById(R.id.win2);
        lose1 = findViewById(R.id.lose1);
        lose2 = findViewById(R.id.lose2);
        draw = findViewById(R.id.draw);
        yourturn = findViewById(R.id.yourturn);
        oppoturn = findViewById(R.id.oppoturn);
        for (int id : CLICKABLES) {
            findViewById(id).setOnClickListener(this);
        }
    }

    void finishGame() {
        switch (winner) {
            case HUMAN:
                if (Math.random() > 0.5)
                    win1.setVisibility(View.VISIBLE);
                else
                    win2.setVisibility(View.VISIBLE);
                if (mode == MODE_MULTI) {
                    Games.Achievements.increment(getApiClient(), getString(R.string.achievement_win_20), 1);
                    score++;
                    Games.Leaderboards.submitScore(getApiClient(),
                            getString(R.string.leaderboard_winners), score);
                } else {
                    score_android++;
                    if (isSignedIn()) {
                        Games.Leaderboards.submitScore(getApiClient(),
                                getString(R.string.leaderboard_winners_android), score_android);
                        if (System.currentTimeMillis() - startTime < 10000)
                            Games.Achievements.unlock(getApiClient(), getString(R.string.achievement_10_seconds));
                    }
                }
                break;
            case COMP:
                if (Math.random() > 0.5)
                    lose1.setVisibility(View.VISIBLE);
                else
                    lose2.setVisibility(View.VISIBLE);
                break;
            case DRAW:
                draw.setVisibility(View.VISIBLE);
                if (mode == MODE_ANDROID)
                    Games.Achievements.unlock(getApiClient(), getString(R.string.achievement_tie));
                break;
        }
    }

    void firework() {
        startActivity(new Intent(this, Firework.class));
    }

    void genMove() {
        Point value;
        if (skill == 0)
            value = genEasy();
        else
            value = genHard();
        if (board[value.x][value.y] >= 0)
            drawFigure(value.x, value.y, -5 - math.random(4));
        else
            winner = DRAW;
        checkWin();
        myTurn = true;
        setTurn();
    }

    private Point genHard() {
        if (skill == 1) {
            AI1 cp = new AI1();
            cp.alphaBetaPruningEnabled = true;
            cp.searchDepth = 3;
            return cp.makeMove(convertBoard());
        } else {
            AI2 cp = new AI2();
            cp.searchDepth = 4;
            return cp.makeMove(convertBoard());
        }
//        if (skill == 2)
//            cp.alphaBetaPruningEnabled = true;
//        else
//            cp.alphaBetaPruningEnabled = false;
    }

    private byte[][] convertBoard() {
        byte[][] c = new byte[size][size];
        for (int i = 0; i < size; i++)
            for (int j = 0; j < size; j++)
                if (board[i][j] >= 0)
                    c[i][j] = 0;
                else if (board[i][j] > -5)
                    c[i][j] = HUMAN;
                else c[i][j] = COMP;
        return c;
    }

    private Point genEasy() {
        TreeMap<Double, Point> map = new TreeMap<Double, Point>();
        weightMoves();
        for (int i = 0; i < size; i++)
            for (int j = 0; j < size; j++)
                map.put(-board[i][j] + Math.random(), new Point(i, j));
        Iterator<Entry<Double, Point>> it = map.entrySet().iterator();
        return it.next().getValue();
    }

    @Override
    protected void onStart() {
        super.onStart();
        EasyTracker.getInstance(this).activityStart(this);
/*
        if (Start.interstitial != null)
            Start.interstitial.show();*/
    }

    @Override
    public void onStop() {
        if (mode == MODE_MULTI) {
            leaveRoom();
            switchToScreen(R.id.screen_wait);
        }
        EasyTracker.getInstance(this).activityStop(this);
        getPreferences(MODE_PRIVATE).edit().putInt(PREF_SCORE, score).putInt(PREF_SCORE_AND, score_android).commit();

        super.onStop();
    }

    void newGame() {
        switchToScreen(R.id.screen_game);
        for (int i = 0; i < size; i++)
            for (int j = 0; j < size; j++) {
                board[i][j] = 0;
            }
        updateBoard();
        win1.setVisibility(View.GONE);
        win2.setVisibility(View.GONE);
        lose1.setVisibility(View.GONE);
        lose2.setVisibility(View.GONE);
        mBallGrid.line5 = null;
        winner = 0;
        oppoReady = false;
        startTime = System.currentTimeMillis();
        if (mode == MODE_ANDROID && skill == 0)
            mHandler.postDelayed(new Runnable() {
                @Override
                public void run() {
                    genMove();
                }
            }, 400);
    }

    @Override
    public void onCreate(Bundle savedInstanceState) {
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN, WindowManager.LayoutParams.FLAG_FULLSCREEN);
        getGameHelper().setMaxAutoSignInAttempts(0);
        super.onCreate(savedInstanceState);
        setContentView(R.layout.main);
        findViews();
        mBallGrid.setNumColumns(size);
        if (Math.random() > 0.5)
            picOffset = 8;
        else
            picOffset = 0;
        mAdapter = new Adapter(this);
        mBallGrid.setAdapter(mAdapter);
        mBallGrid.setOnItemClickListener(new OnItemClickListener() {
            @Override
            public void onItemClick(AdapterView<?> parent, View v, int position, long id) {
                cellPressed(position / Gomoku.size, position % Gomoku.size);
            }
        });
        score = getPreferences(MODE_PRIVATE).getInt(PREF_SCORE, 0);
        score_android = getPreferences(MODE_PRIVATE).getInt(PREF_SCORE_AND, 0);
        if (mode == MODE_ANDROID) newGame();
        else switchToMainScreen();
        setVolumeControlStream(AudioManager.STREAM_MUSIC);
      /*  mHandler.postDelayed(new Runnable() {
            @Override
            public void run() {
                if (adView != null)
                    adView.loadAd(new AdRequest.Builder().addTestDevice(AdRequest.DEVICE_ID_EMULATOR).build());
            }
        }, 30000); */
    }

    void updateBoard() {
        mAdapter.notifyDataSetChanged();
    }

    @Override
    public void onSignInFailed() {
        if (mode == MODE_MULTI) {
            // Switch to screen sign in
            switchToScreen(R.id.screen_sign_in);
        }
    }

    @Override
    public void onSignInSucceeded() {
        if (mode == MODE_MULTI) {
            Games.Invitations.registerInvitationListener(getApiClient(), this);
            if (getInvitationId() != null) {
                acceptInviteToRoom(getInvitationId());
                return;
            }
            displayPlayerNameScoreRank();
            // Switch to screen buttons (random, invite, invite inbox)
            switchToMainScreen();
        }
    }

    void startQuickGame() {
        // quick-start a game with 1 randomly selected opponent
        final int MIN_OPPONENTS = 1, MAX_OPPONENTS = 1;
        Bundle autoMatchCriteria = RoomConfig.createAutoMatchCriteria(MIN_OPPONENTS,
                MAX_OPPONENTS, 0);
        RoomConfig.Builder rtmConfigBuilder = RoomConfig.builder(this);
        rtmConfigBuilder.setMessageReceivedListener(this);
        rtmConfigBuilder.setRoomStatusUpdateListener(this);
        rtmConfigBuilder.setAutoMatchCriteria(autoMatchCriteria);
        switchToScreen(R.id.screen_wait);
        keepScreenOn();
        Games.RealTimeMultiplayer.create(getApiClient(), rtmConfigBuilder.build());
    }

    private void BroadcastMove(byte x, byte y) {
        if (mode != MODE_MULTI) return;
        byte[] message = new byte[2];
        message[0] = x;
        message[1] = y;
        for (Participant p : mParticipants) {
            if (!p.getParticipantId().equals(mMyId)) {
                Games.RealTimeMultiplayer.sendReliableMessage(getApiClient(), null, message,
                        mRoomId, p.getParticipantId());
            }
        }
    }

    private void sendReady() {
        if (mode != MODE_MULTI) return;
        byte[] message = new byte[1];
        for (Participant p : mParticipants) {
            if (!p.getParticipantId().equals(mMyId)) {
                Games.RealTimeMultiplayer.sendReliableMessage(getApiClient(), null, message,
                        mRoomId, p.getParticipantId());
            }
        }
    }

    private void setTurn() {
        if (winner != 0) {
            yourturn.setVisibility(View.GONE);
            oppoturn.setVisibility(View.GONE);
        } else if (myTurn) {
            yourturn.setVisibility(View.VISIBLE);
            oppoturn.setVisibility(View.GONE);
        } else {
            yourturn.setVisibility(View.GONE);
            oppoturn.setVisibility(View.VISIBLE);
        }
    }

    @Override
    public void onRealTimeMessageReceived(RealTimeMessage realTimeMessage) {
        // get real-time message
        byte[] b = realTimeMessage.getMessageData();
        oppoReady = true;
        if (b.length == 2) {
            drawFigure(b[0], b[1], -5 - math.random(4));
            myTurn = true;
            checkWin();
            setTurn();
        }
    }

    @Override
    public void onRoomConnecting(Room room) {
    }

    @Override
    public void onRoomAutoMatching(Room room) {

    }

    @Override
    public void onPeerInvitedToRoom(Room room, List<String> strings) {

    }

    @Override
    public void onPeerDeclined(Room room, List<String> strings) {

    }

    @Override
    public void onPeerJoined(Room room, List<String> strings) {

    }

    @Override
    public void onPeerLeft(Room room, List<String> strings) {

    }

    @Override
    public void onConnectedToRoom(Room room) {
        // get room ID, participants and my ID:
        mRoomId = room.getRoomId();
        mParticipants = room.getParticipants();
        mMyId = room.getParticipantId(Games.Players.getCurrentPlayerId(getApiClient()));
    }

    // Sets the flag to keep this screen on. It's recommended to do that during
    // the
    // handshake when setting up a game, because if the screen turns off, the
    // game will be
    // cancelled.
    void keepScreenOn() {
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }


    // This array lists all the individual screens our game has.

    // Clears the flag that keeps the screen on.
    void stopKeepingScreenOn() {
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }

    // Leave the room.
    void leaveRoom() {
        stopKeepingScreenOn();
        if (mRoomId != null) {
            Games.RealTimeMultiplayer.leave(getApiClient(), this, mRoomId);
            mRoomId = null;
            switchToScreen(R.id.screen_wait);
        } else {
            switchToMainScreen();
        }
    }

    void displayPlayerNameScoreRank() {
        ((TextView) findViewById(R.id.playerDispNameId)).setText(getString(R.string.str_gms_hi)
                + " " + Games.Players.getCurrentPlayer(getApiClient()).getDisplayName() + "!");
    }

    void switchToScreen(int screenId) {
        // make the requested screen visible; hide all others.
        for (int id : SCREENS) {
            findViewById(id).setVisibility(screenId == id ? View.VISIBLE : View.GONE);
        }

        mCurScreen = screenId;
        // should we show the invitation popup?
        boolean showInvPopup;
        if (mIncomingInvitationId == null) {
            // no invitation, so no popup
            showInvPopup = false;
        } else if (mode == MODE_MULTI) {
            // if in multiplayer, only show invitation on main screen
            showInvPopup = (mCurScreen == R.id.screen_main);
        } else {
            // single-player: show on main screen and gameplay screen
            showInvPopup = (mCurScreen == R.id.screen_main || mCurScreen == R.id.screen_game);
        }
        findViewById(R.id.invitation_popup).setVisibility(showInvPopup ? View.VISIBLE : View.GONE);
        findViewById(R.id.invitation_popup).bringToFront();
    }

    void switchToMainScreen() {
        switchToScreen(isSignedIn() ? R.id.screen_main : R.id.screen_sign_in);
    }

    // Handle the result of the "Select players UI" we launched when the user clicked the
    // "Invite friends" button. We react by creating a room with those players.
    private void handleSelectPlayersResult(int response, Intent data) {
        if (response != Activity.RESULT_OK) {
            switchToMainScreen();
            return;
        }

        // get the invitee list
        final ArrayList<String> invitees = data.getStringArrayListExtra(Games.EXTRA_PLAYER_IDS);

        // get the automatch criteria
        Bundle autoMatchCriteria = null;
        int minAutoMatchPlayers = data.getIntExtra(Multiplayer.EXTRA_MIN_AUTOMATCH_PLAYERS, 0);
        int maxAutoMatchPlayers = data.getIntExtra(Multiplayer.EXTRA_MAX_AUTOMATCH_PLAYERS, 0);
        if (minAutoMatchPlayers > 0 || maxAutoMatchPlayers > 0) {
            autoMatchCriteria = RoomConfig.createAutoMatchCriteria(
                    minAutoMatchPlayers, maxAutoMatchPlayers, 0);

        }

        // create the room
        RoomConfig.Builder rtmConfigBuilder = RoomConfig.builder(this);
        rtmConfigBuilder.addPlayersToInvite(invitees);
        rtmConfigBuilder.setMessageReceivedListener(this);
        rtmConfigBuilder.setRoomStatusUpdateListener(this);
        if (autoMatchCriteria != null) {
            rtmConfigBuilder.setAutoMatchCriteria(autoMatchCriteria);
        }
        switchToScreen(R.id.screen_wait);
        keepScreenOn();
        Games.RealTimeMultiplayer.create(getApiClient(), rtmConfigBuilder.build());
    }

    @Override
    public void onDisconnectedFromRoom(Room room) {
        mRoomId = null;
        Toast.makeText(this, getString(R.string.str_gms_leave_opponent_toast), Toast.LENGTH_SHORT).show();
        leaveRoom();
    }

    @Override
    public void onPeersConnected(Room room, List<String> strings) {

    }

    @Override
    public void onPeersDisconnected(Room room, List<String> strings) {

    }

    @Override
    public void onP2PConnected(String s) {

    }

    @Override
    public void onP2PDisconnected(String s) {

    }

    @Override
    public void onRoomCreated(int statusCode, Room room) {
        if (statusCode != GamesStatusCodes.STATUS_OK) {
            return;
        }
        Intent i = Games.RealTimeMultiplayer.getWaitingRoomIntent(getApiClient(), room, Integer.MAX_VALUE);
        startActivityForResult(i, RC_WAITING_ROOM);
    }

    @Override
    public void onJoinedRoom(int statusCode, Room room) {
        if (statusCode != GamesStatusCodes.STATUS_OK) {
            return;
        }
        Intent i = Games.RealTimeMultiplayer.getWaitingRoomIntent(getApiClient(), room, Integer.MAX_VALUE);
        startActivityForResult(i, RC_WAITING_ROOM);
    }

    @Override
    public void onLeftRoom(int i, String s) {
        switchToMainScreen();
    }

    // Show error message about game being cancelled and return to main screen.
    void showGameError() {
        //showAlert(getString(R.string.error), getString(R.string.game_problem));
        switchToMainScreen();
    }

    void updateRoom(Room room) {
        if (room != null) {
            mParticipants = room.getParticipants();
        }
    }

    @Override
    public void onRoomConnected(int statusCode, Room room) {
        if (statusCode != GamesStatusCodes.STATUS_OK) {
            showGameError();
            return;
        }
        updateRoom(room);
    }

    @Override
    public void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        switch (requestCode) {
            case RC_WAITING_ROOM:
                if (resultCode == Activity.RESULT_OK) {
                    Sound.play(this, R.raw.reminder);
                    newGame();
                    sendReady();
                    myTurn = true;
                    setTurn();
                } else if (resultCode == Activity.RESULT_CANCELED) {
                    leaveRoom();
                } else if (resultCode == GamesActivityResultCodes.RESULT_LEFT_ROOM) {
                    leaveRoom();
                }
                break;

            case RC_SELECT_PLAYERS:
                // we got the result from the "select players" UI -- ready to create the room
                handleSelectPlayersResult(resultCode, data);
                break;
            case RC_INVITATION_INBOX:
                // we got the result from the "select invitation" UI (invitation inbox). We're
                // ready to accept the selected invitation:
                handleInvitationInboxResult(resultCode, data);
                break;
        }
    }

    // Handle the result of the invitation inbox UI, where the player can pick an invitation
    // to accept. We react by accepting the selected invitation, if any.
    private void handleInvitationInboxResult(int response, Intent data) {
        if (response != Activity.RESULT_OK) {
            switchToMainScreen();
            return;
        }

        Invitation inv = data.getExtras().getParcelable(Multiplayer.EXTRA_INVITATION);

        // accept invitation
        acceptInviteToRoom(inv.getInvitationId());
    }


    private void inviteGMSPlayers() {
        // show list of invitable players
        Intent intent = Games.RealTimeMultiplayer.getSelectOpponentsIntent(getApiClient(), 1, 1);
        switchToScreen(R.id.screen_wait);
        startActivityForResult(intent, RC_SELECT_PLAYERS);
    }

    // Accept the given invitation.
    void acceptInviteToRoom(String invId) {
        // accept the invitation
        RoomConfig.Builder roomConfigBuilder = RoomConfig.builder(this);
        roomConfigBuilder.setInvitationIdToAccept(invId)
                .setMessageReceivedListener(this)
                .setRoomStatusUpdateListener(this);
        switchToScreen(R.id.screen_wait);
        keepScreenOn();
        Games.RealTimeMultiplayer.join(getApiClient(), roomConfigBuilder.build());
    }

    @Override
    public void onClick(View v) {
        Intent intent;

        switch (v.getId()) {
            case R.id.button_sign_in:
                // user wants to sign in
                beginUserInitiatedSignIn();
                break;
            case R.id.button_sign_out:
                // user wants to sign out
                signOut();
                switchToScreen(R.id.screen_sign_in);
                break;
            case R.id.button_invite_players:
                inviteGMSPlayers();
                break;
            case R.id.button_see_invitations:
                // show list of pending invitations
                intent = Games.Invitations.getInvitationInboxIntent(getApiClient());
                switchToScreen(R.id.screen_wait);
                startActivityForResult(intent, RC_INVITATION_INBOX);
                break;
            case R.id.button_accept_popup_invitation:
                // user wants to accept the invitation shown on the invitation popup
                // (the one we got through the OnInvitationReceivedListener).
                acceptInviteToRoom(mIncomingInvitationId);
                mIncomingInvitationId = null;
                break;
            case R.id.button_quick_game:
                // user wants to play against a random opponent right now
                startQuickGame();
                break;
            case R.id.button_leaderboard:
                startActivityForResult(Games.Leaderboards.getAllLeaderboardsIntent(getApiClient()), RC_UNUSED);
                break;
            case R.id.button_achive:
                startActivityForResult(Games.Achievements.getAchievementsIntent(getApiClient()), RC_UNUSED);
                break;
        }
    }

    @Override
    public void onInvitationReceived(Invitation invitation) {
        // We got an invitation to play a game! So, store it in
        // mIncomingInvitationId
        // and show the popup on the screen.
        mIncomingInvitationId = invitation.getInvitationId();
        ((TextView) findViewById(R.id.incoming_invitation_text)).setText(
                invitation.getInviter().getDisplayName() + " " +
                        getString(R.string.is_inviting_you)
        );
        switchToScreen(mCurScreen); // This will show the invitation popup
    }

    @Override
    public void onInvitationRemoved(String s) {
        //
    }

    class Counts {
        final int[] count = new int[2];
        int free_count;
    }
}

class math {
    static int random(int x) {
        return Gomoku.random.nextInt(x);
    }
}
