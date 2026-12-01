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
                    '("." ".." "output with spaces" "source")
                    (sort (scandir root) string<?))
        (test-equal "preserve the caller's working directory"
                    working-directory (getcwd))
        (test-error "reject packages without build commands"
                    #t
                    (build-package (test-package '()) failed-output
                                   #:source-root root)))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "local package build"))
