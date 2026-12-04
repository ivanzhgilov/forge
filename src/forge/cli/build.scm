(define-module (forge cli build)
  #:use-module (forge build)
  #:use-module (forge cli package-command)
  #:export (run-build))

(define (show-build-help port)
  (display "Usage: forge build PACKAGE [--version VERSION] --output PATH --store PATH\n" port)
  (newline port)
  (display "Build a package from the recipes in packages/.\n" port)
  (display "  --version VERSION  Select a specific version (default: newest)\n" port)
  (display "  --output PATH      Destination for the build plan outputs\n" port)
  (display "  --store PATH       Store directory for reusable build results\n" port))

(define (run-build args)
  (run-package-command "build" args show-build-help
                       (lambda (plan package output store)
                         (assq-ref (build-plan plan output #:store-root store) package))))
