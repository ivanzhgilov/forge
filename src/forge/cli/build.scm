(define-module (forge cli build)
  #:use-module (forge build)
  #:use-module (forge cli package-command)
  #:export (run-build))

(define (show-build-help port)
  (display "Usage: forge build PACKAGE [--version VERSION] [--project DIR] [--package-directory DIR] --output PATH --store PATH\n" port)
  (newline port)
  (display "Build a package from local recipes.\n" port)
  (display "  --project DIR            Root for package sources (default: current directory)\n" port)
  (display "  --package-directory DIR  Recipe directory (default: PROJECT/packages)\n" port)
  (display "  --version VERSION  Select a specific version (default: newest)\n" port)
  (display "  --output PATH      Destination for the build plan outputs\n" port)
  (display "  --store PATH       Store directory for reusable build results\n" port))

(define (run-build args)
  (run-package-command "build" args show-build-help
                       (lambda (plan package output store project)
                         (assq-ref (build-plan plan output #:store-root store
                                               #:source-root project) package))
                       #:extra-options '("--project" "--package-directory")))
