(define-module (forge store)
  #:use-module ((forge store hash) #:prefix hash:)
  #:use-module ((forge store objects) #:prefix objects:)
  #:export (build-key tree-hash profile-input-hash store-lookup store-publish))

(define build-key hash:build-key)
(define tree-hash hash:tree-hash)
(define profile-input-hash hash:profile-input-hash)

(define store-lookup objects:store-lookup)
(define store-publish objects:store-publish)
