(define-module (forge dependency types)
  #:use-module (srfi srfi-9)
  #:use-module (forge version)
  #:export (make-dependency
             dependency?
             dependency-name
             dependency-constraint
             dependency-kind
             dependency-representation))

(define-record-type <dependency>
  (%make-dependency name constraint kind representation)
  dependency?
  (name dependency-name)
  (constraint dependency-constraint)
  (kind dependency-kind)
  (representation dependency-representation))

(define* (make-dependency name constraint kind #:key (as 'output))
  (unless (and (string? name)
               (> (string-length name) 0))
    (error "dependency name must be a non-empty string" name))

  (unless (version-constraint? constraint)
    (error "invalid version constraint" constraint))

  (unless (memq kind '(build runtime))
    (error "invalid dependency kind" kind))

  (unless (memq as '(output profile))
    (error "invalid dependency representation" as))

  (%make-dependency name constraint kind as))
