(define-module (forge store)
  #:use-module ((forge store hash) #:prefix hash:)
  #:export (build-key tree-hash))

(define build-key hash:build-key)
(define tree-hash hash:tree-hash)
