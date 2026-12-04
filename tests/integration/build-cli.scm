(define-module (tests integration build-cli)
  #:use-module (ice-9 popen)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-13)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (write-hello-recipes path build-log)
  (call-with-output-file path
                         (lambda (port)
                           (write '(define-module (packages hello)
                                     #:use-module (forge package)
                                     #:use-module (forge version)
                                     #:export (packages))
                                  port)
                           (newline port)
                           (write
                             `(define packages
                                (map (lambda (version)
                                       (make-package "hello" (string->version version) "source" '()
                                                     #:build-commands
                                                     (list '("cc" "-o" "hello" "hello.c")
                                                           '("sh" "-ec" "install -D -m 755 hello \"$FORGE_OUT/bin/hello\"")
                                                           (list "sh" "-ec"
                                                                 "printf '%s\\n' \"$1\" > \"$FORGE_OUT/version\"
                                                                 printf '%s\\n' \"$1\" >> \"$2\""
                                                                 "record-build" version ,build-log))))
                                     '("1.2" "1.10")))
                             port)
                           (newline port))))

(define (command-result command . args)
  (let* ((pipe (apply open-pipe* OPEN_READ command args))
         (output (get-string-all pipe))
         (status (close-pipe pipe)))
    (list (status:exit-val status) output)))

(define (run-tests)
  (test-begin "build packages through the CLI")

  (let* ((project (getcwd))
         (guile (readlink "/proc/self/exe"))
         (root (mkdtemp "/tmp/forge build cli-XXXXXX"))
         (build-log (string-append root "/build-count")))
    (define (build output . args)
      (apply command-result "/bin/sh" "-c"
             "cd \"$1\" && shift && exec \"$@\" 2>&1"
             "forge-build-cli-test" root
             guile "--no-auto-compile" "-L" (string-append project "/src")
             (string-append project "/src/main.scm")
             "build" "hello" "--output" output "--store" "store" args))

    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir (string-append root "/packages"))
        (mkdir (string-append root "/source"))
        (copy-file "sources/hello/hello.c" (string-append root "/source/hello.c"))
        (write-hello-recipes (string-append root "/packages/hello.scm") build-log)
        (let* ((first (build "first output"))
               (latest (string-trim-right (cadr first))))
          (test-equal "build succeeds without a version" 0 (car first))
          (when (zero? (car first))
            (test-equal "choose the newest version numerically"
                        "1.10\n" (call-with-input-file (string-append latest "/version") get-string-all))
            (test-equal "run the built hello program"
                        '(0 "Hello from Forge!\n")
                        (command-result (string-append latest "/bin/hello")))
            (test-equal "reuse the stored result with a different output directory"
                        first (build "cached output"))
            (test-equal "the recipe ran only once"
                        "1.10\n" (call-with-input-file build-log get-string-all))))
        (let ((pinned (build "pinned output" "--version" "1.2")))
          (test-equal "build succeeds with an explicit version" 0 (car pinned))
          (when (zero? (car pinned))
            (let ((path (string-trim-right (cadr pinned))))
              (test-equal "build the requested older version"
                          "1.2\n" (call-with-input-file (string-append path "/version") get-string-all)))))
        (let ((missing (build "missing output" "--version" "9.0")))
          (test-equal "reject an unavailable version" 1 (car missing))
          (test-assert "report the available versions"
                       (string-contains (cadr missing) "available versions: 1.10, 1.2"))
          (test-assert "leave no output for an unavailable version"
                       (not (file-exists? (string-append root "/missing output"))))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "build packages through the CLI"))
