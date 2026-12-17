;;; undo-tree-tests.el --- Timestamp regression tests  -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'undo-tree)

(ert-deftest undo-tree-test-unmodified-ticks ()
  "Saved nodes accept the tick/frequency time representation."
  (let* ((stamp '(1797410035605213999 . 1000000000))
         (node (undo-tree-make-node nil nil (list (cons t stamp)))))
    (should (undo-tree-node-unmodified-p node stamp))
    (should-not
     (undo-tree-node-unmodified-p node '(1797410035605214000 . 1000000000)))))

(ert-deftest undo-tree-test-unmodified-list-timestamps ()
  "Existing high/low timestamp lists continue to work."
  (let* ((stamp '(27426 19736 102815 55000))
         (node (undo-tree-make-node nil nil (list (cons t stamp)))))
    (should (undo-tree-node-unmodified-p node stamp))
    (should-not
     (undo-tree-node-unmodified-p node '(27426 19736 102815 55001)))))

(ert-deftest undo-tree-test-unmodified-mixed-representations ()
  "Compare timestamps by their values rather than their representations."
  (let* ((stamp '(1797410035605213999 . 1000000000))
         (converted (time-convert stamp 'list))
         (node (undo-tree-make-node nil nil (list (cons t stamp)))))
    (should (undo-tree-node-unmodified-p node converted))
    (setf (undo-tree-node-redo node) (list (cons t converted)))
    (should (undo-tree-node-unmodified-p node stamp))))

(ert-deftest undo-tree-test-unmodified-different-frequencies ()
  "Equivalent tick counts at different frequencies denote the same time."
  (let ((node (undo-tree-make-node
               nil nil '((t 1797410035605000000 . 1000000000)))))
    (should
     (undo-tree-node-unmodified-p node '(1797410035605000 . 1000000)))))

(ert-deftest undo-tree-test-unmodified-child-undo ()
  "A parent's saved state can be recorded in its child's undo changeset."
  (let* ((stamp '(1797410035605213999 . 1000000000))
         (parent (undo-tree-make-node nil nil))
         (child (undo-tree-make-node parent (list (cons t stamp)))))
    (setf (undo-tree-node-next parent) (list child))
    (should (undo-tree-node-unmodified-p parent stamp))))

(ert-deftest undo-tree-test-unmodified-without-mtime ()
  "Without a file time, any saved-state timestamp suffices."
  (let ((node (undo-tree-make-node
               nil nil '((t 1797410035605213999 . 1000000000)))))
    (should (undo-tree-node-unmodified-p node))))

(ert-deftest undo-tree-test-unmodified-without-save-marker ()
  "Ordinary changes and integer save flags are not saved timestamps."
  (dolist (changeset '(nil ((1 . 2)) ((t . 0)) ((t . -1))))
    (let ((node (undo-tree-make-node nil nil changeset)))
      (should-not (undo-tree-node-unmodified-p node))
      (should-not (undo-tree-node-unmodified-p node '(27426 19736 0 0))))))

(ert-deftest undo-tree-test-unmodified-pre-emacs-27 ()
  "Keep the original comparison when `time-equal-p' is unavailable."
  (cl-letf (((symbol-function 'time-equal-p) nil))
    (let ((node (undo-tree-make-node nil nil '((t 27426 19736 0 0)))))
      (should (undo-tree-node-unmodified-p node '(27426 19736 0 0)))
      (should-not (undo-tree-node-unmodified-p node '(27426 19737 0 0)))
      ;; Very old undo markers used (HIGH . LOW), with second precision.
      (setf (undo-tree-node-redo node) '((t 27426 . 19736)))
      (should (undo-tree-node-unmodified-p node '(27426 19736 500000 0)))
      (should-not (undo-tree-node-unmodified-p node '(27426 19737 0 0))))))

(ert-deftest undo-tree-test-visualizer-switch-branches ()
  "Real file edits can be visualized and switched with both time formats."
  (dolist (current-time-list '(nil t))
    (let* ((undo-tree-auto-save-history nil)
           (undo-tree-visualizer-lazy-drawing nil)
           (undo-tree-visualizer-buffer-name
            (generate-new-buffer-name " *undo-tree-time-test*"))
           (file (make-temp-file "undo-tree-time-test-" nil ".txt" "seed\n"))
           buffer)
      (unwind-protect
          (save-window-excursion
            (setq buffer (find-file-noselect file))
            (switch-to-buffer buffer)
            (undo-tree-mode 1)
            (setq buffer-undo-list nil)
            (goto-char (point-max))
            (insert "branch one\n")
            (undo-boundary)
            (undo-list-transfer-to-tree)
            (undo-tree-undo)
            (insert "branch two\n")
            (undo-boundary)
            (undo-list-transfer-to-tree)
            (undo-tree-undo)
            (should (= (length (undo-tree-node-next
                                (undo-tree-current buffer-undo-tree))) 2))
            (undo-tree-visualize)
            (should (eq major-mode 'undo-tree-visualizer-mode))
            (undo-tree-visualize-switch-branch-left 1)
            (should (= (undo-tree-node-branch
                        (undo-tree-current buffer-undo-tree)) 0))
            (undo-tree-visualize-redo 1)
            (with-current-buffer buffer
              (should (equal (buffer-string) "seed\nbranch two\n")))
            (undo-tree-visualize-undo 1)
            (undo-tree-visualize-switch-branch-right 1)
            (should (= (undo-tree-node-branch
                        (undo-tree-current buffer-undo-tree)) 1))
            (undo-tree-visualize-redo 1)
            (with-current-buffer buffer
              (should (equal (buffer-string) "seed\nbranch one\n"))))
        (when (get-buffer undo-tree-visualizer-buffer-name)
          (kill-buffer undo-tree-visualizer-buffer-name))
        (when (buffer-live-p buffer)
          (with-current-buffer buffer
            (set-buffer-modified-p nil))
          (kill-buffer buffer))
        (delete-file file)))))

(provide 'undo-tree-tests)
;;; undo-tree-tests.el ends here
