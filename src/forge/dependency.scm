(define-module (forge dependency)
  #:use-module ((forge dependency types) #:prefix types:)
  #:use-module ((forge dependency resolver) #:prefix resolver:)
  #:export (make-dependency
             dependency?
             dependency-name
             dependency-constraint
             dependency-kind
             dependency-representation
             resolve-dependencies
             build-plan?
             build-plan-packages
             build-plan-edges
             dependency-edge?
             dependency-edge-source
             dependency-edge-target
             dependency-edge-kind
             dependency-edge-representation))

(define make-dependency types:make-dependency)
(define dependency? types:dependency?)
(define dependency-name types:dependency-name)
(define dependency-constraint types:dependency-constraint)
(define dependency-kind types:dependency-kind)
(define dependency-representation types:dependency-representation)

(define resolve-dependencies resolver:resolve-dependencies)
(define build-plan? resolver:build-plan?)
(define build-plan-packages resolver:build-plan-packages)
(define build-plan-edges resolver:build-plan-edges)
(define dependency-edge? resolver:dependency-edge?)
(define dependency-edge-source resolver:dependency-edge-source)
(define dependency-edge-target resolver:dependency-edge-target)
(define dependency-edge-kind resolver:dependency-edge-kind)
(define dependency-edge-representation resolver:dependency-edge-representation)
