# Configure Let's Encrypt production certificate issuance
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-production
spec:
  acme:
    # Use the production ACME endpoint
    server: https://acme-v02.api.letsencrypt.org/directory

    # Store the production ACME account private key
    privateKeySecretRef:
      name: letsencrypt-production-account-key

    # Validate domain ownership using Route 53
    solvers:
      - dns01:
          route53:
            hostedZoneID: "${HOSTED_ZONE_ID}"
        selector:
          dnsZones:
            - "${DOMAIN_NAME}"