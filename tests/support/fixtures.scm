(define-module (tests support fixtures)
  #:use-module (srfi srfi-13)
  #:export (fixture-path))

(define (fixture-path . components)
  (string-join (cons "tests/fixtures" components) "/"))
