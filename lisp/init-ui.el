;;; init-ui.el--- Custom UI configuration 
;;; -*- lexical-binding: t -*-
;;; Commentary:
;;; Code:

;; 安装主题包
(use-package base16-theme
  :straight t
  :defer t)

(with-eval-after-load 'base16-theme
  ;; 修正左侧行号（display-line-numbers-mode 或 linum-mode）
  (set-face-attribute 'line-number nil :height 1.0)
  (set-face-attribute 'line-number-current-line nil :height 1.0)

  (with-eval-after-load 'corfu
    (set-face-attribute 'corfu-default nil :height 1.0)))

(setq modus-themes-mode-line 'nil)

(use-package spacemacs-theme
  :straight t
  :defer t)

;; 全域启用 Emacs 内建的 prettify-symbols-mode
(global-prettify-symbols-mode 1)

;; 游标移到符号上时，自动还原显示原始文字（方便编辑，强烈建议开启）
(setq prettify-symbols-unprettify-at-point 'right-edge)

;; 所有程式語言通用的符號
(defun my/setup-common-prettify-symbols ()
  (dolist (pair '(("lambda" . ?λ)
                  ("fn"     . ?ƒ)   ; Rust / Clojure 等
                  ("sqrt"   . ?√)   ; 平方根
                  ("pi"     . ?π)   ; 圓周率
                  ("alpha"  . ?α)
                  ("beta"   . ?β)))
    (push pair prettify-symbols-alist)))

(add-hook 'prog-mode-hook #'my/setup-common-prettify-symbols)

;; 專屬於 Common Lisp 的符號
(defun my/setup-lisp-prettify-symbols ()
  ;; 如果在 sly-mrepl-mode 也要吃到上面的通用符號，可一併呼叫
  (my/setup-common-prettify-symbols)
  (dolist (pair '(("defun"			. ?ƒ)
                  ("defmacro"		. ?Ɱ)
                  ("nil"			. ?∅)
				  ("funcall"		. ?ℱ)
                  ("apply"        	. ?𝒜)
                  ("eval"         	. ?ℰ)
				  ("defparameter"	. ?𝒫)
				  ("defvar"			. ?𝒱)
				  ("defconstant"	. ?𝒞)))
    (push pair prettify-symbols-alist)))

(add-hook 'lisp-mode-hook #'my/setup-lisp-prettify-symbols)
(add-hook 'sly-mrepl-mode-hook #'my/setup-lisp-prettify-symbols)

;;; -*- lexical-binding: t -*-
;;; ----------------------------------------------
;;; 基础：自动安装所需包
;;; ----------------------------------------------
(dolist (pkg '(powerline spaceline all-the-icons diff-hl))
  (unless (package-installed-p pkg)
    (package-install pkg)))

;;; ----------------------------------------------
;;; 加载必要库
;;; ----------------------------------------------
(require 'powerline)
(require 'spaceline)
(require 'spaceline-config)		;; 必须先载入，提供 spacíeline-install
(require 'all-the-icons)		;; 确保 icon 可用
(require 'diff-hl)

(use-package diff-hl
  :hook ((prog-mode . diff-hl-mode)
         (magit-post-refresh . diff-hl-magit-post-refresh))
  :config
  (diff-hl-flydiff-mode 1))  ;; 实时刷新

;;; ----------------------------------------------
;;; 自定义 mode-line & spaceline face，防止被主题复盖
;;; ----------------------------------------------
(defun my/fix-mode-line-faces (&rest _args)
  "清除所有 mode-line / powerline / spaceline face 的 box/overline, 防止被 modus-themes 复盖"
  (let ((bg "#1E1E1E")
        (fg-active "#ffffff")
        (fg-inactive "#888888"))
    ;; Emacs 29+ 实际使用的 face
    (dolist (face '(mode-line
                    mode-line-active
                    mode-line-inactive))
      (when (facep face)
        (set-face-attribute face nil
                            :background bg
                            :foreground (if (memq face '(mode-line mode-line-active))
                                            fg-active
                                          fg-inactive)
                            :box nil
                            :overline nil
                            :underline nil
                            :height 1.15)))

    ;; powerline / spaceline 相关 face
    (dolist (face '(powerline-active1 powerline-active2
									  powerline-inactive1 powerline-inactive2
									  spaceline-highlight-face
									  spaceline-evil-normal
									  spaceline-evil-insert
									  spaceline-evil-visual
									  spaceline-evil-replace
									  spaceline-evil-motion
									  spaceline-unmodified))
      (when (facep face)
        (set-face-attribute face nil
                            :background bg
                            :box nil
                            :overline nil
                            :underline nil
                            :inherit 'mode-line)))))

;; 在每次 load-theme 后延迟执行，确保复盖所有 theme 动作
(advice-add 'load-theme :after
            (lambda (&rest _)
              (run-at-time 0.1 nil #'my/fix-mode-line-faces)))

;; 启动时先执行一次
(my/fix-mode-line-faces)

;;; ----------------------------------------------
;;; 定义 spaceline segment 专用 face
;;; ----------------------------------------------
(defface my/spaceline-face-theme
  '((t (
		:background "#1E1E1E"
		:foreground "#ffffff" :weight bold)))
  "segments 样式 1" :group 'spaceline)

;;; ----------------------------------------------
;;; powerline 分隔符配置
;;; ----------------------------------------------
(use-package powerline
  :ensure t
  :config
  (setq powerline-default-separator nil)
  (setq powerline-height 40)  ;; 按需调整
  (setq powerline-default-separator-dir 'right) ; 让左右 segment 分割明确
  )

;;; ----------------------------------------------
;;; 定义 spaceline segments & 安装布局
;;; ----------------------------------------------
(use-package spaceline
  :ensure t
  :after powerline
  :config
  
  ;; ------------------- 文件路径 + 文件名 -------------------
  (spaceline-define-segment my-buffer-id
	"显示文件图标 + 缩略路径 + 文件名"
	(when (and (buffer-file-name) (fboundp 'all-the-icons-icon-for-buffer))
	  (let* ((filepath (abbreviate-file-name (buffer-file-name)))
			 ;; 去掉结尾斜杠并分割路径
			 (components (split-string filepath "/" t))
			 ;; 获取最后两个部分：最后一个目录 + 文件名
			 (last-components (last components (min 2 (length components))))
			 (short-path (mapconcat #'identity last-components "/"))
			 (icon (all-the-icons-icon-for-buffer))
			 ;; 给路径加颜色
			 (styled-path (propertize short-path 'face '(:foreground "#d70751"))))
		(concat icon " " styled-path))))


  ;; ------------------- 主模式 -------------------
  (spaceline-define-segment my-major-mode
	"Major mode name."
	(format-mode-line mode-name))

  ;; ------------------- 保存文件 -------------------
  (defvar my/save-status-show-text nil
	"指示是否在 modeline 中显示保存状态的文字。")

  (defun my/show-saved-status-text ()
	"保存后短暂显示 Saved 文字。"
	(setq my/save-status-show-text t)
	(run-at-time "3 sec" nil
				 (lambda ()
				   (setq my/save-status-show-text nil)
				   (force-mode-line-update))))

  (defun my/setup-save-status-hook ()
	"在当前 buffer 中设置保存状态显示的钩子。"
	(add-hook 'after-save-hook #'my/show-saved-status-text nil t))

  (add-hook 'find-file-hook #'my/setup-save-status-hook)

  (spaceline-define-segment my-save-status
	"显示保存状态图标 + 文本提示。"
	(let* ((modified (buffer-modified-p))
		   (icon (all-the-icons-material "save"
										 :height 1.0
										 :v-adjust -0.1
										 :face `(:foreground ,(if modified "#ff6600" "#66ff66"))))
		   (text (cond
				  (modified (propertize " No Save" 'face '(:foreground "#ff6600")))
				  (my/save-status-show-text (propertize " Saved" 'face '(:foreground "#66ff66")))
				  (t ""))))
	  (concat icon text)))

  ;; ----------------- lsp状态段 -----------------
  ;; 定义一个全局变量来保存 dap-hydra 的状态
  (defvar my-dap-hydra-active nil
	"非 nil 表示当前 dap-hydra 激活，应显示 DAP-Mode 状态。")

  ;; 定义包装函数，将 dap-hydra 激活期间设置 my-dap-hydra-active 为 t，
  ;; 当 hydra 退出时复位为 nil
  (defun my-dap-hydra-wrapper (orig-fun &rest args)
	"包装 dap-hydra 类命令，在执行前设置 my-dap-hydra-active 为 t，退出后复位为 nil。"
	(setq my-dap-hydra-active t)
	(force-mode-line-update)
	(unwind-protect
		(apply orig-fun args)
	  (setq my-dap-hydra-active nil)
	  (force-mode-line-update)))

  ;; 尝试包装 dap-hydra 入口命令
  (when (fboundp 'dap-hydra)
	(advice-add 'dap-hydra :around #'my-dap-hydra-wrapper))
  (when (fboundp 'dap-hydra/body)
	(advice-add 'dap-hydra/body :around #'my-dap-hydra-wrapper))

  ;; ------------------- time显示 -------------------
  (spaceline-define-segment my-time
	"Current time string with FontAwesome clock icon."
	(concat
	 (all-the-icons-faicon "clock-o"
						   :height 1.0
						   :v-adjust 0
						   :face '(:foreground "#ff8533"))
	 " "
	 (format-time-string "%H:%M")))

  ;; ------------------- 光标位置 ------------------
  (spaceline-define-segment my-position
	"以 [ 行:列 ] 方式显示光标位置，并为数字部分设置红色背景。"
	(let* ((line (propertize (format-mode-line "%l")
							 'face '(:background "#ff0000" :foreground "black")))
		   (col  (propertize (format-mode-line "%c")
							 'face '(:background "#ff0000" :foreground "black")))
		   (sep  (propertize ":" 'face '(:background "#ff0000" :foreground "black"))))
	  (concat
	   " ["
	   line sep col
	   "]")))

;;; ==============================
;;; Diff-hl Segment for Spaceline
;;; ==============================
  (spaceline-define-segment my-diff-hl
	"使用 `diff-hl` 显示 Git 变更统计：+新增 -删除 ~修改，前置 Git 图标
	若未启用 diff-hl 或无变更时，仅显示 Git 图标"
	(when (and (bound-and-true-p diff-hl-mode)
			   buffer-file-name
			   (vc-backend buffer-file-name))
	  (let* ((added    (diff-hl-insert-count))
			 (deleted  (diff-hl-delete-count))
			 (changed  (diff-hl-change-count))
			 (has-diff (or (> added 0) (> deleted 0) (> changed 0))))
		(concat
		 ;; 图标部分
		 (all-the-icons-faicon "git"
							   :height 1.0
							   :v-adjust 0
							   :face '(:foreground "#f1502f"))
		 " "
		 ;; 内容部分
		 (if has-diff
			 (string-trim
			  (concat
			   (when (> added 0)   (format "+%d " added))
			   (when (> deleted 0) (format "-%d " deleted))
			   (when (> changed 0) (format "~%d " changed))))
		   "Clean")))))

  (defun diff-hl-insert-count ()
	"统计当前 buffer 中 diff-hl 插入的行数。"
	(diff-hl--count-overlays 'diff-hl-insert))

  (defun diff-hl-delete-count ()
	"统计当前 buffer 中 diff-hl 删除的行数。"
	(diff-hl--count-overlays 'diff-hl-delete))

  (defun diff-hl-change-count ()
	"统计当前 buffer 中 diff-hl 修改的行数。"
	(diff-hl--count-overlays 'diff-hl-change))

  (defun diff-hl--count-overlays (type)
	"统计所有属于 TYPE 的 overlay（由 diff-hl 管理）。"
	(let ((count 0))
	  (dolist (ov (overlays-in (point-min) (point-max)))
		(when (eq (overlay-get ov 'face) type)
		  (setq count (1+ count))))
	  count))

;;; ----------------------------------------------
;;; 定义文件统计 segment
;;; ----------------------------------------------
  (spaceline-define-segment my-file-stats
	"显示当前文件的字符数、单词数和行数，图标 + 彩色显示。"
	(when buffer-file-name
	  (let* ((char-count (buffer-size))
			 (word-count (count-words (point-min) (point-max)))
			 (line-count (count-lines (point-min) (point-max)))
			 ;; 显示文字
			 (file-char (propertize "𝐂" 'face '(:foreground "#ffcc00")))
			 (file-word (propertize "𝐖" 'face '(:foreground "#66ff66")))
			 (file-line (propertize "𝐋" 'face '(:foreground "#66ccff"))))
		;; 拼接显示内容
		(format "%s %d %s %d %s %d"
				file-char char-count
				file-word word-count
				file-line line-count))))

;;; ----------------------------------------------
;;; 以百分比显示当前在buffer中的位置
;;; ----------------------------------------------
  (spaceline-define-segment buffer-percent-position
	"以百分比显示当前在 buffer 中的位置。"
	(let* ((total (point-max))
		   (pos (point))
		   (percent (if (> total 0)
						(floor (* 100 (/ (float pos) total)))
					  0)))
	  (format "%d%%%%" percent)))

  ;; -------------------------------
  ;; 安装 spaceline 布局，并指定 face
  ;; -------------------------------
  (spaceline-install
	'main
	;; 左侧 segments 列表
	`((my-buffer-id    :face 'my/spaceline-face-theme :priority 100 :max-width 40)	; buffer 名称 + 图标
	  (my-save-status  :face 'my/spaceline-face-theme :priority 95)					; 文件保存
	  (my-major-mode   :face 'my/spaceline-face-theme :priority 90)					; major-mode 名称
	  (my-position    	:face 'my/spaceline-face-theme :priority 80)				; 行:列
	  (buffer-percent-position :face 'my/spaceline-face-theme :priority 75)			; 以百分比显示当前在buffer中的位置
	  (my-file-stats	  :face 'my/spaceline-face-theme :priority 60)				; 字数计算
	  (my-time        :face 'my/spaceline-face-theme :priority 50)					; 时间
	  (my-diff-hl		  :face 'my/spaceline-face-theme :priority 45))				; git
	;; 右侧 segments 列表
	`())

  ;; 确保安装完成后刷新
  (powerline-reset))

;;; ----------------------------------------------
;;; 启用spaceline 主函数与时钟
;;; ----------------------------------------------
(display-time-mode 1)
(setq display-time-default-load-average nil)

(setq-default mode-line-end-spaces (make-string 0 ?\s))
(setq-default truncate-lines t)
(setq-default mode-line-format '("%e" (:eval (spaceline-ml-main))))

;;; ----------------------------------------------
;;; 解决 base16 主题问题
;;; ----------------------------------------------
(defun my/fix-base16-faces ()
  (set-face-attribute 'line-number nil :height 'unspecified :inherit 'default)
  (set-face-attribute 'line-number-current-line nil :height 'unspecified :inherit 'default)
  ;; base16 很多元件继承 fixed-pitch，若它被写死高度也会导致无法缩放
  (set-face-attribute 'fixed-pitch nil :height 'unspecified))

(defun my/corfu-sync-text-scale (&rest _)
  "让 Corfu 弹出视窗同步目前 buffer 的 text-scale 缩放比例。"
  (let ((scale (if (bound-and-true-p text-scale-mode)
                   (expt text-scale-mode-step text-scale-mode-amount)
                 1.0)))
    (set-face-attribute 'corfu-default nil :height scale)))

;; 在 Corfu 载入后套用设定并挂载函数
(with-eval-after-load 'corfu
  (set-face-attribute 'corfu-default nil :height 'unspecified)
  (advice-add 'corfu--popup-show :before #'my/corfu-sync-text-scale))

;;; ----------------------------------------------
;;; 交互式主题切换函数
;;; ----------------------------------------------
(defun my/switch-theme ()
  "交互式切换主题"
  (interactive)
  (let* ((other-themes (mapcar #'symbol-name (custom-available-themes)))
         (theme-list other-themes)
         (choice (completing-read "选择主题: " theme-list nil t)))
    ;; 先关闭所有已启用主题
    (mapc #'disable-theme custom-enabled-themes)
	
    (load-theme (intern choice) t)
	(my/fix-base16-faces)
    (message "已切换至 %s" choice)

    ;; 每次切换主题后自动刷新 mode-line
    (my/fix-mode-line-faces)

    ;; 如果使用 powerline 或 spaceline，刷新它
    (when (fboundp 'powerline-reset)
      (powerline-reset))))

;; 全局快捷键：使用 C-t 快速切换主题
(global-set-key (kbd "C-t") 'my/switch-theme)

;; 推荐主题
;; base16-darkviolet base16-pico base16-blueforest base16-atlas base16-apathy
;; base16-uwunicorn base16-greenscreen base16-miami base16-blueish base16-ascendancy
(load-theme 'base16-darkviolet t)

(my/fix-base16-faces)

(provide 'init-ui)
