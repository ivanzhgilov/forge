(define-module (tests integration build-plan)
  #:use-module (forge build)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (test-package name version dependencies commands)
  (make-package name (string->version version) "source" dependencies
                #:build-commands commands))

(define (make-library version)
  (test-package "library" version '()
                (list (list "sh" "-c" "printf '%s' \"$1\" > \"$FORGE_OUT/version\""
                            "step" version))))

(define (make-app commands)
  (test-package "app" "1.0"
                (list
                  (make-dependency "library" (version-exactly (string->version "1.0"))
                                   'build)
                  (make-dependency "library" (version-exactly (string->version "2.0"))
                                   'runtime))
                commands))

(define (run-tests)
  (test-begin "execute dependency build plans")

  (let* ((root (mkdtemp "/tmp/forge plan test-XXXXXX"))
         (source (string-append root "/source"))
         (output-root (string-append root "/output:debug"))
         (failure-root (string-append root "/failed"))
         (library-1 (make-library "1.0"))
         (library-2 (make-library "2.0"))
         (catalog (make-package-catalog (list library-2 library-1)))
         (app
           (make-app
             '(("sh" "-ec"
                "test \"$FORGE_BUILD_INPUT_COUNT\" -eq 1
                test \"$FORGE_RUNTIME_INPUT_COUNT\" -eq 1
                cat \"$FORGE_BUILD_INPUT_1/version\" \"$FORGE_RUNTIME_INPUT_1/version\" > \"$FORGE_OUT/result\""))))
                (plan (resolve-dependencies catalog app)))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir source)
        (let ((outputs (build-plan plan output-root #:source-root root)))
          (test-equal "return outputs in dependency order"
                      (list library-1 library-2 app)
                      (map car outputs))
          (test-equal "pass different versions for build and runtime edges"
                      "1.02.0"
                      (call-with-input-file
                        (string-append (assq-ref outputs app) "/result")
                        get-string-all))
          (test-error "reject an existing plan output directory"
                      #t
                      (build-plan plan output-root #:source-root root))
          (test-assert "preserve a previous plan output"
                       (file-exists? (string-append (assq-ref outputs app) "/result"))))

        (let* ((store (string-append root "/store"))
               (cached-output-root (string-append root "/cached"))
               (outputs (build-plan plan cached-output-root
                                    #:source-root root #:store-root store))
               (application-output (assq-ref outputs app)))
          (test-equal "supply the requested dependency versions from the store"
                      "1.02.0"
                      (call-with-input-file
                        (string-append application-output "/result") get-string-all))
          (test-equal "link the plan dependency outputs to their stored paths"
                      (list (assq-ref outputs library-1) (assq-ref outputs library-2))
                      (list (readlink (string-append cached-output-root "/package-1"))
                            (readlink (string-append cached-output-root "/package-2")))))

        (test-error "report a failed package in the plan"
                    #t
                    (build-plan (resolve-dependencies catalog (make-app '(("sh" "-c" "exit 7"))))
                                failure-root #:source-root root))
        (test-assert "remove completed dependency outputs when the plan fails"
                     (not (file-exists? failure-root))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

             (test-end "execute dependency build plans"))
