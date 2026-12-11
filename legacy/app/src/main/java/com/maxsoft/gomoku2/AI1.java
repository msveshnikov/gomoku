package com.maxsoft.gomoku2;


import android.graphics.Point;

public final class AI1 {
    public boolean alphaBetaPruningEnabled;
    public int searchDepth;

    private static final int MAXWIN = 1000000;
    private static final int MINWIN = -1000000;
    private long startTime;

    static final class Stats {
        final int capped2;
        final int uncapped2;

        final int capped3;
        final int uncapped3;

        final int capped4;
        final int uncapped4;

        Stats(final byte[][] board, final byte piece) {
            uncapped2 = inARow(board, 2, 0, piece);
            capped2 = inARow(board, 2, 1, piece);

            uncapped3 = inARow(board, 3, 0, piece);
            capped3 = inARow(board, 3, 1, piece);

            uncapped4 = inARow(board, 4, 0, piece);
            capped4 = inARow(board, 4, 1, piece);
        }

    }

    AI1() {
        searchDepth = 3;
        alphaBetaPruningEnabled = true;
    }

    public Point makeMove(final byte[][] board) {
        final Point computerMove = new Point();

        // Do a computer makeMove.
        int alpha = MINWIN - 1;
        int beta = MAXWIN + 1;
        startTime = System.currentTimeMillis();

        move(0, searchDepth, board, computerMove, Gomoku.COMP, alpha, beta);

        return computerMove;
    }

    private int move(final int curdepth, final int maxdepth,
                     final byte[][] board,
                     final Point squareOut, final byte turn, int alpha, int beta) {
        if (curdepth == maxdepth) {
            return eval(board);
        }

        int max = MINWIN - 1;
        int min = MAXWIN + 1;

        final Point potentialSquare = new Point();

        int moveVal;
        Point s = new Point();
        s.x = -1;
        s.y = -1;
        while (getNextPossibleMove(s, board)) {
            final byte[][] b = Gomoku.clone(board);
            b[s.x][s.y] = turn;

            if (turn == Gomoku.COMP) {
                switch (terminalTest(b)) {
                    case Gomoku.HUMAN:
                        moveVal = MINWIN;
                        break;
                    case Gomoku.COMP:
                        moveVal = MAXWIN;
                        break;
                    default:
                        moveVal = move(curdepth + 1, maxdepth, b, potentialSquare,
                                Gomoku.HUMAN, alpha, beta);
                        break;
                }

                if (moveVal > max) {
                    squareOut.x = s.x;
                    squareOut.y = s.y;
                    max = moveVal;
                }

                if (alphaBetaPruningEnabled) {
                    alpha = alpha > moveVal ? alpha : moveVal;
                    if (alpha >= beta) {
                        return beta;
                    }
                }
            } else {
                switch (terminalTest(b)) {
                    case Gomoku.HUMAN:
                        moveVal = MINWIN;
                        break;
                    case Gomoku.COMP:
                        moveVal = MAXWIN;
                        break;
                    default:
                        moveVal = move(curdepth + 1, maxdepth, b, potentialSquare,
                                Gomoku.COMP, alpha, beta);
                        break;
                }

                if (moveVal < min) {
                    squareOut.x = s.x;
                    squareOut.y = s.y;
                    min = moveVal;
                }

                if (alphaBetaPruningEnabled) {
                    beta = beta < moveVal ? beta : moveVal;
                    if (beta <= alpha) {
                        return alpha;
                    }
                }
            }
        }

        if (alphaBetaPruningEnabled) {
            return turn == Gomoku.COMP ? alpha : beta;
        }


        return turn == Gomoku.COMP ? max : min;
    }

    private static boolean getNextPossibleMove(final Point square, final byte[][] parentBoard) {
        int row = square.x;
        int col = square.y;

        if (row == -1 || col == -1) {
            row = 0;
            col = 0;
        } else {
            ++col;
            if (col == Gomoku.size) {
                ++row;
                col = 0;
            }
        }

        while (row < Gomoku.size) {
            while (col < Gomoku.size) {
                if (parentBoard[row][col] == 0
                        && hasAdjacentPieces(parentBoard, row, col)) {
                    square.x = row;
                    square.y = col;
                    return true;
                }

                ++col;
            }

            col = 0;
            ++row;
        }

        return false;
    }

    static boolean hasAdjacentPieces(final byte[][] board, final int row, final int col) {
        for (int r = row - 1; r <= row + 1; ++r) {
            for (int c = col - 1; c <= col + 1; ++c) {
                if (r == row && c == col) {
                    continue;
                }

                if (r >= 0 && r < Gomoku.size && c >= 0 && c < Gomoku.size) {
                    if (board[r][c] != 0) {
                        return true;
                    }
                }
            }
        }

        return false;
    }

    static int terminalTest(final byte[][] board) {
        int numOfEmptySquares = Gomoku.size * Gomoku.size;

        for (int row = 0; row < Gomoku.size; ++row) {
            for (int col = 0; col < Gomoku.size; ++col) {
                if (board[row][col] != 0) {
                    --numOfEmptySquares;
                    switch (victory(board, row, col)) {
                        case Gomoku.HUMAN:
                            return Gomoku.HUMAN;

                        case Gomoku.COMP:
                            return Gomoku.COMP;

                        default:
                            break;
                    }
                }
            }
        }

        return numOfEmptySquares == 0 ? Gomoku.DRAW : 0;
    }

    static int victory(final byte[][] board, final int row, final int col) {
        final int playerPiece = board[row][col];

        if (playerPiece == 0) {
            return 0;
        }

        if (inARowAt(board, row, col, 5, 2) > 0) {
            return playerPiece == Gomoku.HUMAN ? Gomoku.HUMAN : Gomoku.COMP;
        }

        return 0;
    }

    static int inARowAt(final byte[][] board, final int row, final int col,
                        final int num, final int maxcaps) {

        int count = 0;
        int r;
        int c;

        final int playerPiece = board[row][col];
        final int opponentPiece = playerPiece == Gomoku.HUMAN
                ? Gomoku.COMP : Gomoku.HUMAN;

        if (playerPiece == 0) {
            return 0;
        }

        // Check right.
        if (Gomoku.size - col >= num) {
            boolean inarow = true;

            for (c = col + 1; c < col + num && inarow; ++c) {
                if (board[row][c] != playerPiece) {
                    inarow = false;
                }
            }

            if (inarow) {
                int capCount = 0;

                if (col == 0) {
                    capCount++;
                } else {
                    if (board[row][col - 1] == opponentPiece) {
                        capCount++;
                    }
                }

                if (col + num == Gomoku.size) {
                    capCount++;
                } else {
                    if (board[row][col + num] == opponentPiece) {
                        capCount++;
                    }
                }

                if (capCount <= maxcaps) {
                    count++;
                }
            }
        }

        // Check down.
        if (Gomoku.size - row >= num) {
            boolean inarow = true;

            for (r = row + 1; r < row + num && inarow; ++r) {
                if (board[r][col] != playerPiece) {
                    inarow = false;
                }
            }

            if (inarow) {
                int capCount = 0;
                if (row == 0) {
                    capCount++;
                } else {
                    if (board[row - 1][col] == opponentPiece) {
                        capCount++;
                    }
                }

                if (row + num == Gomoku.size) {
                    capCount++;
                } else if (board[row + num][col] == opponentPiece) {
                    capCount++;
                }

                if (capCount <= maxcaps) {
                    count++;
                }
            }
        }

        // Check down-right
        if (Gomoku.size - row >= num && Gomoku.size - col >= num) {
            boolean inarow = true;

            for (r = row + 1, c = (col + 1);
                 r < row + num && c < col + num && inarow; r++, c++) {
                if (board[r][c] != playerPiece) {
                    inarow = false;
                }
            }

            if (inarow) {
                int capCount = 0;

                // Upper-left bounds.
                if (row == 0 || col == 0) {
                    capCount++;
                } else if (board[row - 1][col - 1] == opponentPiece)
                    capCount++;

                // Lower-right bounds.
                if (row + num == Gomoku.size || col + num == Gomoku.size) {
                    capCount++;
                } else if (board[row + num][col + num] == opponentPiece)
                    capCount++;


                if (capCount <= maxcaps) {
                    count++;
                }
            }
        }

        // Check down-left
        if (Gomoku.size - row >= num && col >= num - 1) {
            boolean inarow = true;

            for (r = row + 1, c = col - 1;
                 r < row + num && c >= 0 && inarow; r++, c--) {
                if (board[r][c] != playerPiece) {
                    inarow = false;
                }
            }

            if (inarow) {
                int capCount = 0;

                // Lower-left bounds.
                if (row == Gomoku.size - 1 || col - num == 0) {
                    capCount++;
                } else {
                    if (board[row + 1][col - 1] == opponentPiece) {
                        capCount++;
                    }
                }

                // Upper-right bounds.
                if (row == 0 || col == Gomoku.size - 1) {
                    capCount++;
                } else {
                    if (board[row - 1][col + 1] == opponentPiece) {
                        capCount++;
                    }
                }

                if (capCount <= maxcaps) {
                    count++;
                }

            }
        }

        return count;
    }

    static int inARow(final byte[][] board, final int num, final int maxcaps, final int piece) {
        int count = 0;

        for (int row = 0; row < Gomoku.size; ++row) {
            for (int col = 0; col < Gomoku.size; ++col) {
                if (board[row][col] == piece && inARowAt(board, row, col, num, maxcaps) != 0) {
                    count++;
                }
            }
        }

        return count;
    }


    public static int eval(final byte[][] b) {
        final Stats c = new Stats(b, Gomoku.COMP);
        final Stats u = new Stats(b, Gomoku.HUMAN);

        int retVal = 0;

        if (u.uncapped4 > 0) {
            return MINWIN;
        }


        if (c.uncapped4 > 0) {
            return MAXWIN;
        }

        retVal += c.capped2 * 5;
        retVal -= u.capped2 * 5;

        retVal += c.uncapped2 * 10;
        retVal -= u.uncapped2 * 10;

        retVal += c.capped3 * 20;
        retVal -= u.capped3 * 30;

        retVal += c.uncapped3 * 100;
        retVal -= u.uncapped3 * 120;

        retVal += c.capped4 * 500;
        retVal -= u.capped4 * 500;

        return Math.max(MINWIN, Math.min(MAXWIN, retVal));
    }
}
