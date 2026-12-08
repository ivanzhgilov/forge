(define-module (forge package types)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:use-module ((srfi srfi-13) #:select (string-index))
  #:use-module (forge dependency types)
  #:use-module (forge version)
  #:use-module (forge package rules)
  #:export (make-package
             package?
             package-name
             package-version
             package-source
             package-source-file-name
             package-dependencies
             package-build-commands
             package-install
             package-layout))

(define-record-type <package>
  (%make-package name version source source-file-name dependencies build-commands install layout)
  package?
  (name package-name)
  (version package-version)
  (source package-source)
  (source-file-name package-source-file-name)
  (dependencies package-dependencies)
  (build-commands package-build-commands)
  (install package-install)
  (layout package-layout))

(define (non-empty-string? value)
  (and (string? value)
       (> (string-length value) 0)))

(define (build-command? command)
  (and (list? command)
       (pair? command)
       (non-empty-string? (car command))
       (every string? (cdr command))))

(define* (make-package name version source dependencies
                       #:key source-file-name (build-commands '()) (install '()) (layout '()))
  (unless (non-empty-string? name)
    (error "package name must be a non-empty string" name))

  (unless (version? version)
    (error "package version must be a version object" version))

  (unless (non-empty-string? source)
    (error "package source must be a non-empty string" source))

  (when source-file-name
    (unless (and (non-empty-string? source-file-name)
                 (not (member source-file-name '("." "..")))
                 (not (string-index source-file-name #\/))
                 (not (string-index source-file-name (integer->char 0))))
      (error "expected a single source file name" source-file-name)))

  (unless (and (list? dependencies)
               (every dependency? dependencies))
    (error "package dependencies must be a list of dependencies"
           dependencies))

  (unless (and (list? build-commands)
               (every build-command? build-commands))
    (error "package build commands must be lists of program names and arguments"
           build-commands))

  (installation-plan install)
  (validate-layout name dependencies layout)
  (%make-package name version source source-file-name dependencies build-commands install layout))
