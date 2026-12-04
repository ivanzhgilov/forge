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
  (test-begin "package commands through the CLI")

  (let* ((project (getcwd))
         (guile (readlink "/proc/self/exe"))
         (root (mkdtemp "/tmp/forge build cli-XXXXXX"))
         (build-log (string-append root "/build-count")))
    (define (run-cli command output . args)
      (apply command-result "/bin/sh" "-c"
             "cd \"$1\" && shift && exec \"$@\" 2>&1"
             "forge-package-cli-test" root
             guile "--no-auto-compile" "-L" (string-append project "/src")
             (string-append project "/src/main.scm")
             command "hello" "--output" output "--store" "store" args))

    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir (string-append root "/packages"))
        (mkdir (string-append root "/source"))
        (copy-file "sources/hello/hello.c" (string-append root "/source/hello.c"))
        (write-hello-recipes (string-append root "/packages/hello.scm") build-log)
        (let* ((first (run-cli "build" "first output"))
               (latest (string-trim-right (cadr first))))
          (test-equal "build succeeds without a version" 0 (car first))
          (when (zero? (car first))
            (test-equal "choose the newest version numerically"
                        "1.10\n" (call-with-input-file (string-append latest "/version") get-string-all))
            (test-equal "run the built hello program"
                        '(0 "Hello from Forge!\n")
                        (command-result (string-append latest "/bin/hello")))
            (test-equal "reuse the stored result with a different output directory"
                        first (run-cli "build" "cached output"))
            (test-equal "the recipe ran only once"
                        "1.10\n" (call-with-input-file build-log get-string-all))))
        (let ((pinned (run-cli "build" "pinned output" "--version" "1.2")))
          (test-equal "build succeeds with an explicit version" 0 (car pinned))
          (when (zero? (car pinned))
            (let ((path (string-trim-right (cadr pinned))))
              (test-equal "build the requested older version"
                          "1.2\n" (call-with-input-file (string-append path "/version") get-string-all))
              (test-group "create a profile from a stored build"
                          (let* ((builds-before (call-with-input-file build-log get-string-all))
                                 (destination (string-append (canonicalize-path root) "/hello profile"))
                                 (profile (run-cli "profile" "hello profile" "--version" "1.2"))
                                 (program (string-append destination "/bin/hello")))
                            (test-equal "profile creation succeeds and reports its path"
                                        (list 0 (string-append destination "\n"))
                                        profile)
                            (when (equal? 0 (car profile))
                              (test-equal "link hello directly to the stored output"
                                          (string-append path "/bin/hello")
                                          (readlink program))
                              (test-equal "run hello from the profile"
                                          '(0 "Hello from Forge!\n")
                                          (command-result program)))
                            (test-equal "profile creation does not run the recipe again"
                                        builds-before
                                        (call-with-input-file build-log get-string-all)))))))
        (let ((missing (run-cli "build" "missing output" "--version" "9.0")))
          (test-equal "reject an unavailable version" 1 (car missing))
          (test-assert "report the available versions"
                       (string-contains (cadr missing) "available versions: 1.10, 1.2"))
          (test-assert "leave no output for an unavailable version"
                       (not (file-exists? (string-append root "/missing output")))))
        (mkdir (string-append root "/my project"))
        (rename-file (string-append root "/source") (string-append root "/my project/source"))
        (rename-file (string-append root "/packages") (string-append root "/my project/packages"))
        (test-equal "resolve the default recipes and sources from the selected project"
                    0 (car (run-cli "build" "project output" "--project" "my project")))
        (rename-file (string-append root "/my project/packages") (string-append root "/recipes"))
        (test-equal "resolve an explicit recipe directory from the invoking directory"
                    0 (car (run-cli "build" "custom output" "--package-directory" "recipes"
                                    "--project" "my project"))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "package commands through the CLI"))
