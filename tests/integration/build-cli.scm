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
    (define (invoke-packages command . args)
      (apply command-result "/bin/sh" "-c"
             "cd \"$1\" && shift && exec \"$@\" 2>&1"
             "forge-package-cli-test" root
             guile "--no-auto-compile" "-L" (string-append project "/src")
             (string-append project "/src/main.scm")
             command args))
    (define (invoke command . args)
      (apply invoke-packages command "hello" args))
    (define (run-cli command output . args)
      (apply invoke command "--output" output "--store" "store" args))

    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir (string-append root "/packages"))
        (mkdir (string-append root "/source"))
        (copy-file "sources/hello/hello.c" (string-append root "/source/hello.c"))
        (write-hello-recipes (string-append root "/packages/hello.scm") build-log)
        (copy-file "tests/fixtures/consumers.scm" (string-append root "/packages/consumers.scm"))
        (test-equal "resolve every name before starting any build"
                    1 (car (invoke-packages "build" "left" "absent")))
        (test-assert "unknown second name leaves the dependency unbuilt"
                     (not (file-exists? build-log)))
        (test-equal "reject a version for multiple packages"
                    2 (car (invoke-packages "build" "left" "right" "--version" "1.0")))
        (let ((result (invoke-packages "build" "right" "left" "--output" "batch output")))
          (test-equal "build two packages into a new output directory" 0 (car result))
          (when (zero? (car result))
            (test-equal "print stored outputs in argument order"
                        '("right" "left")
                        (map (lambda (path)
                               (call-with-input-file (string-append path "/name") get-string-all))
                             (string-split (string-trim-right (cadr result)) #\newline)))
            (for-each (lambda (name)
                        (test-assert "publish each versioned output"
                                     (file-is-directory? (string-append root "/batch output/" name "-1.0"))))
                      '("right" "left"))
            (test-equal "build the shared dependency exactly once"
                        "1.10\n" (call-with-input-file build-log get-string-all))))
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
        (let ((default-build (invoke "build"))
              (profile-path (string-append root "/profiles/hello-1.10")))
          (test-equal "build succeeds with default paths" 0 (car default-build))
          (test-equal "repeat a build with default paths"
                      (list 0 (cadr default-build)) (invoke "build"))
          (test-assert "default build publishes the selected version"
                       (file-exists? (string-append root "/build/hello-1.10/package-1/bin/hello")))
          (test-equal "create the default profile" (list 0 (string-append profile-path "\n"))
                      (invoke "profile"))
          (call-with-output-file (string-append root "/source/hello.c")
                                 (lambda (port) (display "int main(void) { return 7; }" port)))
          (test-equal "replace a profile after the source changes" 0 (car (invoke "profile")))
          (test-equal "run the new generation" '(7 "")
                      (command-result (string-append profile-path "/bin/hello")))
          (call-with-output-file (string-append root "/source/hello.c")
                                 (lambda (port) (display "invalid C" port)))
          (test-equal "a failed rebuild reports an error" 1 (car (invoke "profile")))
          (test-equal "the previous profile still runs" '(7 "")
                      (command-result (string-append profile-path "/bin/hello")))
          (copy-file "sources/hello/hello.c" (string-append root "/source/hello.c"))
          (test-equal "refuse an unmanaged destination" 1
                      (car (invoke "build" "--output" "source")))
          (test-assert "preserve user files" (file-exists? (string-append root "/source/hello.c"))))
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
