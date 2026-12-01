(define-module (tests integration hello-profile)
  #:use-module (forge build)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge profile)
  #:use-module (ice-9 popen)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (run-tests)
  (test-begin "run hello from a package profile")

  (let* ((catalog (load-package-catalog "packages"))
         (package (car (package-catalog-find catalog "hello")))
         (plan (resolve-dependencies catalog package))
         (root (mkdtemp "/tmp/forge hello profile-XXXXXX"))
         (build (string-append root "/build"))
         (store (string-append root "/store"))
         (destination (string-append root "/profile")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (let* ((outputs (build-plan plan build #:store-root store))
               (profile (create-profile plan (list package) outputs destination))
               (program (string-append profile "/bin/hello")))
          (test-equal "link the profile executable directly to the stored output"
                      (string-append (assq-ref outputs package) "/bin/hello")
                      (readlink program))

          (rename-file build (string-append root "/moved-build"))
          (let* ((pipe (open-pipe* OPEN_READ program))
                 (output (get-string-all pipe))
                 (status (close-pipe pipe)))
            (test-equal "hello exits successfully from the profile"
                        0 (status:exit-val status))
            (test-equal "hello prints its greeting from the profile"
                        "Hello from Forge!\n" output))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "run hello from a package profile"))
