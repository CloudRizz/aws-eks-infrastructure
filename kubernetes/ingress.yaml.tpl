# Expose the NGINX application through the ingress controller
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: nginx
  namespace: demo
  annotations:
    # Request a production TLS certificate
    cert-manager.io/cluster-issuer: letsencrypt-production
spec:
  # Select the NGINX Ingress Controller
  ingressClassName: nginx

  # Configure TLS for the application hostname
  tls:
    - hosts:
        - "nginx.${DOMAIN_NAME}"
      secretName: nginx-production-tls

  # Route requests to the application Service
  rules:
    - host: "nginx.${DOMAIN_NAME}"
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: nginx
                port:
                  number: 80