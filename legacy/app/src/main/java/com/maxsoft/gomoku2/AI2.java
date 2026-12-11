package com.maxsoft.gomoku2;

import android.graphics.Point;

import java.util.ArrayList;
import java.util.List;


/**
 * Implementation of AI bot using alpha-beta algorithm.
 *
 * @author asiron
 */
public class AI2 {

    /**
     * Depth up to which algorithm will run
     */
    public int searchDepth;

    public AI2() {
        searchDepth = 3;
    }

    public Point makeMove(final byte[][] board) {
      /*
      AlphaBeta optimizer
     */
        AlphaBeta ab = new AlphaBeta(new Node(board, null, Gomoku.HUMAN));
        return ab.algorithm(searchDepth);
    }
}


/**
 * Implementation of Alpha-Beta pruning algorithm for Gomoku.
 * Builds up MinMax search tree and traverses through it meanwhile pruning
 * branches that do not need checking
 *
 * @author asiron
 */
class AlphaBeta {

    /**
     * Best move after performing alpha-beta pruning
     */
    private Point bestMove;

    /**
     * Root of a search tree
     */
    private final Node root;


    /**
     * Creates AlphaBeta with root of a search tree
     *
     * @param _root GomokuBoard without running the algorithm, first node
     */
    public AlphaBeta(Node _root) {
        root = _root;
        bestMove = new Point(0, 0);
    }


    /**
     * Runs alpha-beta algorithm up to given depth
     *
     * @return Point found in search tree
     */
    public Point algorithm(int depth) {
        alphaBeta(root, depth, -1000001, 1000001, Gomoku.COMP, Gomoku.HUMAN);
        return bestMove;
    }

    /**
     * Implementation of alpha-beta pruning algorithm in recursive version
     *
     * @param node     Current node of search tree that we are on
     * @param depth    Desired search depth, used as base case for recursion
     * @param alpha    Best already explored option along the path to the root for the maximizer
     * @param beta     Best already explored option along the path to the root for the minimizer
     * @param player   Current player, maximizer or minimizer
     * @param opponent Next player, complementary to player
     * @return Pair of 1. value from Eval function 2. found point
     */
    private int alphaBeta(Node node, int depth, int alpha, int beta, byte player, byte opponent) {

        // if depth is equal to 0, then we return eval function of current node
        // *we assume we can't reach terminal nodes, so we dont check for them*
        if (depth == 0) {
            return (int) (node.evaluate(Gomoku.COMP) * 0.9 - node.evaluate(Gomoku.HUMAN));
            //return AI1.eval(node.board);
        }

        if ((Gomoku.HUMAN == player) && node.isGameOver(Gomoku.COMP)) {
            return 1000000;
        }

        if ((Gomoku.COMP == player) && node.isGameOver(Gomoku.HUMAN)) {
            return -1000000;
        }

        if (player == Gomoku.COMP) {
            node.createChildren();
            for (Node child : node.children) {

                int temp = alphaBeta(child, depth - 1, alpha, beta, opponent, player);

                if (alpha < temp) {
                    alpha = temp;
                    if (node == root) {
                        bestMove = child.getLastMove();
                    }
                }

                if (beta <= alpha) {
                    node.children.clear();
                    return alpha;
                }
            }
            node.children.clear();
            return alpha;

        } else {

            node.createChildren();
            for (Node child : node.children) {

                int temp = alphaBeta(child, depth - 1, alpha, beta, opponent, player);

                if (beta > temp) {
                    beta = temp;
                    if (node == root) {
                        bestMove = child.getLastMove();
                    }
                }
                if (beta <= alpha) {
                    node.children.clear();
                    return beta;
                }
            }
            node.children.clear();
            return beta;
        }

    }
}


/**
 * Node class for each *gamestate*, consists of current game board and
 * undefined number of children, which are further *gamestates*
 *
 * @author asiron
 */
class Node {

    /**
     * Move that was made in this node
     */
    private final Point lastMove;

    /**
     * Player that placed last pawn
     */
    private final byte lastPlayer;

    /**
     * List of children, due to undefined number of
     * children at given point in time
     */
    public List<Node> children;

    /**
     * Board with current gamestates
     */
    public final byte[][] board;

    /**
     * Creates new node and initializes its values
     *
     * @param oldBoard is a board from previous node
     * @param newMove  is a Point selected as a move for this node
     * @param player   is a player type ( min or max ) selected for this node
     */
    public Node(byte[][] oldBoard, Point newMove, byte player) {

        //Initializes lastMove - subject to change
        lastMove = newMove;

        //Initializes lastPlayer
        lastPlayer = player;

        //Copies old board of points and adds new point that was selected
        //for this node
        this.board = Gomoku.clone(oldBoard);
        if (lastMove != null) this.board[lastMove.x][lastMove.y] = player;
    }

    /**
     * Creates children for a given node and assigns moves to them
     */
    public void createChildren() {

        List<Point> adjacencyList = new ArrayList<Point>();

        for (int i = 0; i < Gomoku.size; ++i) {
            for (int j = 0; j < Gomoku.size; ++j) {
                if ((board[i][j] == Gomoku.COMP) || (board[i][j] == Gomoku.HUMAN)) {
                    for (int x = -1; x <= 1; ++x) {
                        for (int y = -1; y <= 1; ++y) {
                            if (i + x >= 0 && i + x < Gomoku.size && j + y >= 0 && j + y < Gomoku.size)
                                if ((board[i + x][j + y] == 0) && (!adjacencyList.contains(new Point(i + x, j + y)))) {
                                    adjacencyList.add(new Point(i + x, j + y));
                                }
                        }
                    }
                }
            }
        }
        children = new ArrayList<Node>();
        // Creates children based on adjacencyList
        for (Point p : adjacencyList) {
            children.add(new Node(board, p, lastPlayer == Gomoku.COMP ? Gomoku.HUMAN : Gomoku.COMP));
        }
    }

    /**
     * Checks if game will end if it comes to this state for given player
     *
     * @param player will check game board for this player
     */
    public boolean isGameOver(byte player) {

        // Analyze columns
        for (int i = 0; i < Gomoku.size; ++i) {
            for (int j = 0; j < Gomoku.size - 4; ++j) {
                boolean playerFlag = true;
                for (int k = 0; k <= 4; ++k) {
                    if (board[i][j + k] != player) {
                        playerFlag = false;
                    }
                    if (!playerFlag) {
                        break;
                    }
                }
                if (playerFlag) {
                    return playerFlag;
                }
            }
        }

        // Analyze rows
        for (int j = 0; j < Gomoku.size; ++j) {
            for (int i = 0; i < Gomoku.size - 4; ++i) {
                boolean playerFlag = true;
                for (int k = 0; k <= 4; ++k) {
                    if (board[i + k][j] != player) {
                        playerFlag = false;
                    }
                    if (!playerFlag) {
                        break;
                    }
                }
                if (playerFlag) {
                    return playerFlag;
                }
            }
        }

        //Analyze left diagonals
        for (int i = 0; i < Gomoku.size - 4; ++i) {
            for (int j = 0; j < Gomoku.size - 4; ++j) {
                boolean playerFlag = true;
                for (int k = 0; k <= 4; ++k) {
                    if (board[i + k][j + k] != player) {
                        playerFlag = false;
                    }
                    if (!playerFlag) {
                        break;
                    }
                }
                if (playerFlag) {
                    return playerFlag;
                }
            }
        }

        //Analyze right diagonals
        for (int i = 4; i < Gomoku.size; ++i) {
            for (int j = 0; j < Gomoku.size - 4; ++j) {
                boolean playerFlag = true;
                for (int k = 0; k <= 4; ++k) {
                    if (board[i - k][j + k] != player) {
                        playerFlag = false;
                    }
                    if (!playerFlag) {
                        break;
                    }
                }
                if (playerFlag) {
                    return playerFlag;
                }
            }
        }
        return false;
    }

    /**
     * Evaluation function for leaves
     *
     * @param player Evaluates node for given player
     * @return integer which is an evaluation of leaves
     */
    public int evaluate(byte player) {

        int result = 0;

        //Look for doubles, triples, and so on
        int patterns[] = new int[3];
        for (int i = 0; i < 3; ++i)
            patterns[i] = 3 + i;

        for (int i : patterns) {

            //Analyze columns
            for (int x = 0; x < Gomoku.size; ++x) {
                for (int y = 0; y < Gomoku.size - i + 1; ++y) {
                    boolean flag = true;
                    for (int k = 0; k <= i - 1; ++k) {
                        if (board[x][y + k] != player) {
                            flag = false;
                            break;
                        }
                    }
                    if (flag)
                        result += Math.pow(10, i);
                }
            }

            //Analyze rows
            for (int y = 0; y < Gomoku.size; ++y) {
                for (int x = 0; x < Gomoku.size - i + 1; ++x) {
                    boolean flag = true;
                    for (int k = 0; k <= i - 1; ++k) {
                        if (board[x + k][y] != player) {
                            flag = false;
                            break;
                        }
                    }
                    if (flag)
                        result += Math.pow(10, i);
                }
            }

            //Analyze left diagonals
            for (int x = 0; x < Gomoku.size - i + 1; ++x) {
                for (int y = 0; y < Gomoku.size - i + 1; ++y) {
                    boolean flag = true;
                    for (int k = 0; k <= i - 1; ++k) {
                        if (board[x + k][y + k] != player) {
                            flag = false;
                            break;
                        }
                    }
                    if (flag)
                        result += Math.pow(10, i);
                }
            }

            //Analyze right diagonals
            for (int x = i - 1; x < Gomoku.size; ++x) {
                for (int y = 0; y < Gomoku.size - i + 1; ++y) {
                    boolean flag = true;
                    for (int k = 0; k <= i - 1; ++k) {
                        if (board[x - k][y + k] != player) {
                            flag = false;
                            break;
                        }
                    }
                    if (flag)
                        result += Math.pow(10, i);
                }
            }
        }

        return result;
    }

    /**
     * Returns last move
     *
     * @return lastMove as in move made in this node
     */
    public Point getLastMove() {
        return lastMove;
    }
}

