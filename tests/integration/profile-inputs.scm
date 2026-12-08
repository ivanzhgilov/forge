(define-module (tests integration profile-inputs)
  #:use-module (forge build)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (read-text path)
  (call-with-input-file path get-string-all))

(define (run-tests)
  (test-begin "dependency profiles during builds")
  (let* ((root (mkdtemp "/tmp/forge profile inputs-XXXXXX"))
         (store (string-append root "/store"))
         (log (string-append root "/calls"))
         (record (string-append root "/last-input"))
         (version (string->version "1.0"))
         (catalog (load-package-catalog "packages"))
         (greeting (car (package-catalog-find catalog "greeting"))))
    (define (run name package packages cache)
      (let* ((plan (resolve-dependencies (make-package-catalog packages) package))
             (outputs (build-plan plan (string-append root "/" name) #:store-root cache)))
        (assq-ref outputs package)))
    (define (consumer command)
      (make-package "consumer" version "sources/greeting"
                    (list (make-dependency "greeting" (any-version) 'build)
                          (make-dependency "greeting" (any-version) 'build #:as 'profile)
                          (make-dependency "greeting" (any-version) 'runtime #:as 'profile))
                    #:build-commands
                    (list (list "sh" "-ec"
                                (string-append "printf %s \"$FORGE_BUILD_INPUT_2\" > \"$1\"\n"
                                               command)
                                "consumer" record))))
    (define (probe name text target representation)
      (let* ((data (make-package "data" version "sources/greeting-data" '()
                                 #:build-commands
                                 (list (list "sh" "-ec" "printf %s \"$1\" > \"$FORGE_OUT/msg\""
                                             "data" text))))
             (tool (make-package "tool" version "sources/greeting"
                                 (list (make-dependency "data" (any-version) 'runtime))
                                 #:install '((executable "greeting.sh" "tool"))
                                 #:layout (list (list target '(dependency "data" "msg")))))
             (app (make-package "app" version "sources/greeting"
                                (list (make-dependency "tool" (any-version) 'build #:as representation))
                                #:build-commands
                                (list (list "sh" "-ec"
                                            "printf x >> \"$1\"
                                            cd \"$FORGE_BUILD_INPUT_1\"
                                            if test -f libexec/tool/a; then cat libexec/tool/a
                                            elif test -f libexec/tool/b; then printf b; cat libexec/tool/b
                                            else printf raw; fi > \"$FORGE_OUT/result\""
                                            "probe" log)))))
        (read-text (string-append (run name app (list data tool) store) "/result"))))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (let ((packages (list greeting (car (package-catalog-find catalog "greeting-data"))))
              (app (consumer
                     "test \"$FORGE_BUILD_INPUT_COUNT\" = 2
                     test \"$FORGE_RUNTIME_INPUT_COUNT\" = 1
                     test ! -e \"$FORGE_BUILD_INPUT_1/libexec\"
                     \"$FORGE_BUILD_INPUT_2/bin/greeting\" > \"$FORGE_OUT/result\"
                     \"$FORGE_RUNTIME_INPUT_1/bin/greeting\" >> \"$FORGE_OUT/result\"")))
                     (for-each
                       (lambda (name cache)
                         (let ((output (run name app packages cache)))
                           (test-equal "execute both profile inputs in declaration order"
                                       "Hello from a runtime dependency!\nHello from a runtime dependency!\n"
                                       (read-text (string-append output "/result")))
                           (test-assert "remove temporary input after success"
                                        (not (file-exists? (read-text record))))))
                       '("local" "stored") (list #f store))
                     (test-error "propagate a failed consumer" #t
                                 (run "failed" (consumer "exit 7") packages store))
                     (test-assert "remove temporary input after failure"
                                  (not (file-exists? (read-text record)))))
        (test-equal "read a dependency resource" "one" (probe "first" "one" "a" 'profile))
        (test-equal "reuse a profile input" "one" (probe "repeat" "one" "a" 'profile))
        (test-equal "skip the consumer on a cache hit" "x" (read-text log))
        (test-equal "invalidate on transitive content changes"
                    "two" (probe "changed" "two" "a" 'profile))
        (test-equal "invalidate on layout-only changes"
                    "btwo" (probe "layout" "two" "b" 'profile))
        (test-equal "distinguish the raw output from its profile"
                    "raw" (probe "raw" "two" "b" 'output))
        (test-equal "ignore layout changes for raw outputs"
                    "raw" (probe "raw-again" "two" "a" 'output))
        (test-equal "execute only on cache misses" "xxxx" (read-text log)))
              (lambda () (system* "rm" "-rf" "--" root))))
        (test-end "dependency profiles during builds"))
