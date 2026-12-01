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

  (test-end "build the hello package"))
