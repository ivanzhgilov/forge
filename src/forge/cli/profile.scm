(define-module (forge cli profile)
  #:use-module (forge build)
  #:use-module (forge cli package-command)
  #:use-module (forge profile)
  #:export (run-profile))

(define (show-profile-help port)
  (display "Usage: forge profile PACKAGE [--version VERSION] --output PATH --store PATH\n" port)
  (newline port)
  (display "Create a profile for a package and its runtime dependencies.\n" port)
  (display "  --version VERSION  Select a specific version (default: newest)\n" port)
  (display "  --output PATH      Destination for the profile\n" port)
  (display "  --store PATH       Store directory for reusable build results\n" port))

(define (build-profile plan package destination store project)
  (let ((work (mkdtemp "/tmp/forge-profile-cli-XXXXXX")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (let ((outputs (build-plan plan (string-append work "/build") #:store-root store
                                   #:source-root project)))
          (create-profile plan (list package) outputs destination)))
      (lambda ()
        (unless (zero? (system* "rm" "-rf" "--" work))
          (error "unable to clean temporary directory" work))))))

(define (run-profile args)
  (run-package-command "profile" args show-profile-help build-profile))
