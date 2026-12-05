(define-module (forge cli build)
  #:use-module (forge build)
  #:use-module (forge cli package-command)
  #:export (run-build))

(define (show-build-help port)
  (display "Usage: forge build PACKAGE [PACKAGE ...] [--version VERSION] [--project DIR] [--package-directory DIR] [--output PATH] [--store PATH]\n" port)
  (newline port)
  (display "Build packages from local recipes and print their store paths in argument order.\n" port)
  (display "  --project DIR            Root for package sources (default: current directory)\n" port)
  (display "  --package-directory DIR  Recipe directory (default: PROJECT/packages)\n" port)
  (display "  --version VERSION  Select a version for a single package (default: newest)\n" port)
  (display "  --output PATH      Exact output for one package, parent of NAME-VERSION outputs for several\n" port)
  (display "  --store PATH       Store directory (default: PROJECT/store)\n" port))

(define (run-build args)
  (run-package-command "build" args "build" show-build-help
                       (lambda (plan package output store project)
                         (assq-ref (build-plan plan output #:store-root store
                                               #:source-root project) package))
                       #:multiple? #t))
