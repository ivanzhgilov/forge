(define-module (forge package types)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:use-module (forge dependency types)
  #:use-module (forge version)
  #:export (make-package
             package?
             package-name
             package-version
             package-source
             package-dependencies
             package-build-commands))

(define-record-type <package>
  (%make-package name version source dependencies build-commands)
  package?
  (name package-name)
  (version package-version)
  (source package-source)
  (dependencies package-dependencies)
  (build-commands package-build-commands))

(define (non-empty-string? value)
  (and (string? value)
       (> (string-length value) 0)))

(define (build-command? command)
  (and (list? command)
       (pair? command)
       (non-empty-string? (car command))
       (every string? (cdr command))))

(define* (make-package name version source dependencies
                       #:key (build-commands '()))
  (unless (non-empty-string? name)
    (error "package name must be a non-empty string" name))

  (unless (version? version)
    (error "package version must be a version object" version))

  (unless (non-empty-string? source)
    (error "package source must be a non-empty string" source))

  (unless (and (list? dependencies)
               (every dependency? dependencies))
    (error "package dependencies must be a list of dependencies"
           dependencies))

  (unless (and (list? build-commands)
               (every build-command? build-commands))
    (error "package build commands must be lists of program names and arguments"
           build-commands))

  (%make-package name version source dependencies build-commands))
