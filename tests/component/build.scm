(define-module (tests component build)
  #:use-module (forge build)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (test-package commands)
  (make-package "example" (string->version "1.0") "source" '()
                #:build-commands commands))

(define (run-tests)
  (test-begin "local package build")

  (let* ((root (mkdtemp "/tmp/forge test build-XXXXXX"))
         (source (string-append root "/source"))
         (input (string-append source "/input.txt"))
         (output (string-append root "/output with spaces"))
         (failed-output (string-append root "/failed"))
         (working-directory (getcwd)))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir source)
        (call-with-output-file input
                               (lambda (port) (display "original" port)))
        (let ((pkg (make-package "data" (string->version "1") "source" '()
                                 #:install '((file "input.txt" "share/text")
                                             (executable "input.txt" "demo")
                                             (image "input.txt"))))
              (dir (string-append root "/installed")))
          (build-package pkg dir #:source-root root)
          (test-equal "install data without a build command" "original"
                      (call-with-input-file (string-append dir "/share/text") get-string-all))
          (test-equal "set executable and image permissions" '(#o755 #o644)
                      (map (lambda (name) (stat:perms (stat (string-append dir name))))
                           '("/bin/demo" "/boot/input.txt"))))
        (for-each
          (lambda (command)
            (test-error "reject symlink escapes and existing targets" #t
                        (build-package
                          (make-package "data" (string->version "1") "source" '()
                                        #:build-commands (list (list "sh" "-ec" command))
                                        #:install '((file "input.txt" "share/text")))
                          failed-output #:source-root root))
            (test-assert "no partial installation" (not (file-exists? failed-output))))
          '("ln -s . \"$FORGE_OUT/share\""
            "ln -sf /etc/passwd input.txt"
            "mkdir \"$FORGE_OUT/share\" && touch \"$FORGE_OUT/share/text\""))

        (let ((package
                (test-package
                  '(("sh" "-c" "printf '%s' \"$1\" > input.txt" "step" "new ; $value")
                    ("sh" "-c" "cp input.txt \"$FORGE_OUT/result.txt\"")))))
          (test-equal "publish the output directory"
                      output
                      (build-package package output #:source-root root))
          (test-equal "preserve argument boundaries and run commands in order"
                      "new ; $value"
                      (call-with-input-file
                        (string-append output "/result.txt") get-string-all))
          (test-equal "leave the original source unchanged"
                      "original"
                      (call-with-input-file input get-string-all))
          (test-error "reject an existing output directory"
                      #t
                      (build-package package output #:source-root root)))

        (test-error "fail when a command exits unsuccessfully"
                    #t
                    (build-package
                      (test-package
                        '(("sh" "-c" "touch \"$FORGE_OUT/partial\"")
                          ("sh" "-c" "exit 7")))
                      failed-output #:source-root root))
        (test-assert "do not publish partial output"
                     (not (file-exists? failed-output)))
        (test-equal "remove temporary directories after success and failure"
                    '("." ".." "installed" "output with spaces" "source")
                    (sort (scandir root) string<?))
        (test-equal "preserve the caller's working directory"
                    working-directory (getcwd))
        (test-error "reject packages without build commands or installation rules"
                    #t
                    (build-package (test-package '()) failed-output
                                   #:source-root root)))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "local package build"))
