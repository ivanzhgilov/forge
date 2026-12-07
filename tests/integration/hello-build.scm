(define-module (tests integration hello-build)
  #:use-module (forge build)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (ice-9 popen)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (run-tests)
  (test-begin "build the hello package")

  (let* ((catalog (load-package-catalog "packages"))
         (package (car (package-catalog-find catalog "hello")))
         (plan (resolve-dependencies catalog package))
         (directory (mkdtemp "/tmp/forge hello test-XXXXXX")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (let* ((outputs (build-plan plan (string-append directory "/build")))
               (program (string-append (assq-ref outputs package) "/bin/hello"))
               (pipe (open-pipe* OPEN_READ program))
               (output (get-string-all pipe))
               (status (close-pipe pipe)))
          (test-equal "the built hello exits successfully" 0 (status:exit-val status))
          (test-equal "the built hello prints its greeting"
                      "Hello from Forge!\n"
                      output)))
      (lambda ()
        (system* "rm" "-rf" "--" directory))))

  (let* ((catalog (load-package-catalog "packages"))
         (recipe (car (package-catalog-find catalog "hello")))
         (root (mkdtemp "/tmp/forge hello cache-XXXXXX"))
         (source (string-append root "/source"))
         (source-file (string-append source "/hello.c"))
         (build-log (string-append root "/build-count"))
         (store (string-append root "/store"))
         (package
           (make-package (package-name recipe) (package-version recipe) source
                         (package-dependencies recipe)
                         #:install (package-install recipe)
                         #:build-commands
                         (append (package-build-commands recipe)
                                 (list (list "sh" "-c" "printf x >> \"$1\""
                                             "record-build" build-log)))))
         (plan (resolve-dependencies catalog package)))
    (define (build-hello name)
      (assq-ref (build-plan plan (string-append root "/" name) #:store-root store)
                package))

    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir source)
        (copy-file "sources/hello/hello.c" source-file)
        (let ((first (build-hello "first")))
          (test-equal "execute the recipe on a cache miss"
                      "x" (call-with-input-file build-log get-string-all))
          (test-equal "return the same stored path on a cache hit"
                      first (build-hello "second"))
          (test-equal "skip the recipe on a cache hit"
                      "x" (call-with-input-file build-log get-string-all))
          (test-equal "link plan outputs to stored objects"
                      first (readlink (string-append root "/second/package-1")))

          (call-with-output-file source-file
                                 (lambda (port)
                                   (display "#include <stdio.h>\nint main(void) { puts(\"Updated hello!\"); return 0; }\n"
                                            port)))
          (let* ((updated (build-hello "updated"))
                 (pipe (open-pipe* OPEN_READ (string-append updated "/bin/hello")))
                 (output (get-string-all pipe))
                 (status (close-pipe pipe)))
            (test-equal "run the recipe again after changing the source"
                        "xx" (call-with-input-file build-log get-string-all))
            (test-assert "store the changed output at a new path"
                         (not (string=? first updated)))
            (test-equal "run the rebuilt hello"
                        '(0 . "Updated hello!\n")
                        (cons (status:exit-val status) output)))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "build the hello package"))
