;;; init-lisp.el --- setttings for lisp
;;; -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

;; -----------------------------------------------
;; Common Lisp
;; -----------------------------------------------
(use-package sly
  :ensure t
  :init
  ;; 指定你的 Common Lisp 实现，例如使用 SBCL
  (setq inferior-lisp-program "sbcl")
  :config
  ;; 启用 sly-fancy 增强功能
  (sly-setup '(sly-fancy)))

(use-package sly-asdf :after sly)
(use-package sly-quicklisp :after sly)
(use-package sly-macrostep :after sly)

(defun my/common-lisp-pair-behavior ()
  "在 SLY / Common Lisp 下也让光标留在括号内。"
  (setq-local electric-pair-inhibit-predicate
              (lambda (char)
                ;; 保留默认判断，但不要因为是 Lisp 就放到括号外
                (electric-pair-default-inhibit char))))

(add-hook 'sly-mode-hook #'my/common-lisp-pair-behavior)
(add-hook 'lisp-mode-hook #'my/common-lisp-pair-behavior)

;; 讓補全出現在最底部的 Minibuffer
(setq completion-in-region-function
      (lambda (&rest args)
        (apply (if vertico-mode
                   #'consult-completion-in-region
                 #'completion--in-region)
               args)))

;; 移除 SLY 強行掛上去的補全攔截器
(with-eval-after-load 'sly
  (advice-remove 'completion-in-region-function #'sly--completion-in-region-function)
  (setq sly-symbol-completion-mode nil))

(with-eval-after-load 'consult
  (advice-add 'consult-completion-in-region :around
              (lambda (orig-fun start end collection &optional predicate)
                (let* ((ann-fn (plist-get completion-extra-properties :annotation-function))
                       (width (- (frame-width) 2))
                       (completion-extra-properties
                        (if ann-fn
                            (plist-put (copy-sequence completion-extra-properties)
                                       :annotation-function
                                       (lambda (cand)
                                         (when-let ((ann (funcall ann-fn cand)))
                                           (let* ((ann-str (string-trim ann))
                                                  (spaces (max 2 (- width (string-width cand) (string-width ann-str)))))
                                             (concat (make-string spaces ?\s)
                                                     (propertize ann-str 'face 'marginalia-documentation))))))
                          completion-extra-properties)))
                  (funcall orig-fun start end collection predicate)))))

;; 在 Minibuffer 補全時，按 C-M-& 在 Minibuffer 正上方顯示幫助文檔，並將光標移過去
(with-eval-after-load 'vertico
  (defvar my/minibuffer-doc-win nil)

  (defun my/minibuffer-show-doc-and-focus ()
    "在 Minibuffer 正上方顯示當前選中符號的幫助文檔，並移動光標至該視窗。"
    (interactive)
    (when (minibufferp)
      (let* ((cand (substring-no-properties (vertico--candidate)))
             (doc-buf-fn (plist-get completion-extra-properties :company-doc-buffer))
             (doc-buf (cond
                       ;; 1. 優先抓取 SLY / LSP / Cape 提供的文檔緩衝區
                       (doc-buf-fn (funcall doc-buf-fn cand))
                       ;; 2. 若是 Emacs Lisp 符號，產生標準 *Help* 文檔
                       ((intern-soft cand)
                        (save-window-excursion
                          (describe-symbol (intern-soft cand))
                          (get-buffer "*Help*"))))))
        (if (buffer-live-p doc-buf)
            (progn
              ;; 如果之前已經開過文檔視窗，先關閉舊的，保證永遠只有一個乾淨的視窗
              (when (window-live-p my/minibuffer-doc-win)
                (delete-window my/minibuffer-doc-win))
              ;; 在 Minibuffer 正上方建立一個橫跨全寬、高度 10 行的文檔視窗並切換光標過去
              (setq my/minibuffer-doc-win
                    (display-buffer
                     doc-buf
                     '((display-buffer-at-bottom)
                       (window-height . 10)
                       (inhibit-same-window . t))))
              (when (window-live-p my/minibuffer-doc-win)
                (select-window my/minibuffer-doc-win)
                (goto-char (point-min))))
          (message "符號 [%s] 沒有可用的幫助文檔" cand)))))

  ;; 綁定快捷鍵 C-M-& 到 Vertico (Minibuffer) 內
  (define-key vertico-map (kbd "C-M-&") #'my/minibuffer-show-doc-and-focus)

  ;; 當 Minibuffer 結束（按 Enter 確認或 C-g 取消）時，自動關閉該文檔視窗恢復原本雙欄排版
  (add-hook 'minibuffer-exit-hook
            (lambda ()
              (when (window-live-p my/minibuffer-doc-win)
                (delete-window my/minibuffer-doc-win)
                (setq my/minibuffer-doc-win nil)))))

;; -----------------------------------------------
;; Clojure Lisp
;; -----------------------------------------------
(use-package clojure-mode
  :straight t)

(use-package cider
  :straight t
  :hook (clojure-mode . cider-mode)
  :config
  (setq cider-repl-display-help-banner nil
        cider-allow-jack-in-without-project t
        cider-repl-pop-to-buffer-on-connect t))

(use-package flycheck-clj-kondo
  :straight t
  :after (flycheck clojure-mode))

;; ---------------------------------------------
;; 🔒 防止 clojure-mode 触发任何 lsp/eglot
;; ---------------------------------------------
(with-eval-after-load 'clojure-mode
  (setq-local lsp-enabled-clients nil)
  (remove-hook 'clojure-mode-hook #'lsp)
  (remove-hook 'clojure-mode-hook #'lsp-deferred)
  (remove-hook 'clojure-mode-hook #'eglot-ensure))

(use-package paredit
  :ensure t
  :hook ((lisp-mode
          emacs-lisp-mode
          clojure-mode
          clojurescript-mode
          slime-repl-mode
          sly-mrepl-mode
          cider-repl-mode) . enable-paredit-mode)
  :config
  ;; 定義一個輔助函式，只在特定的 REPL buffer 中把 RET 還給原本的模式
  (defun my/paredit-disable-ret-in-repl ()
    (let ((oldmap (cdr (assoc 'paredit-mode minor-mode-map-alist)))
          (newmap (make-sparse-keymap)))
      (set-keymap-parent newmap oldmap)
      (define-key newmap (kbd "RET") nil)
      (make-local-variable 'minor-mode-overriding-map-alist)
      (push `(paredit-mode . ,newmap) minor-mode-overriding-map-alist)))

  ;; 套用到 SLY、CIDER 與 SLIME 的 REPL
  (add-hook 'sly-mrepl-mode-hook #'my/paredit-disable-ret-in-repl)
  (add-hook 'cider-repl-mode-hook #'my/paredit-disable-ret-in-repl)
  (add-hook 'slime-repl-mode-hook #'my/paredit-disable-ret-in-repl))

(provide 'init-lisp)
