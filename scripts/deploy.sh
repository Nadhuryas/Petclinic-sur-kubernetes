#!/usr/bin/env bash
# ----------------------------------------------------------
#  Déploie l’ensemble des manifests dans l’ordre
#  1. namespace
#  2. secret
#  3. pvc
#  4. mysql (deployment + service)
#  5. petclinic (configmap + deployment + service)
# ----------------------------------------------------------
set -e
NAMESPACE="petclinic-dev"

echo ">>> Création du namespace"
kubectl apply -f - <<EOF
apiVersion: v1
kind: Namespace
metadata:
  name: ${NAMESPACE}
EOF

echo ">>> MySQL – Secret / PVC / Deployment / Service"
kubectl apply -f mysql/mysql-secret.yaml
kubectl apply -f mysql/mysql-pvc.yaml
kubectl apply -f mysql/mysql-deployment.yaml
kubectl apply -f mysql/mysql-service.yaml

echo ">>> Attente démarrage MySQL..."
kubectl -n ${NAMESPACE} rollout status deploy/mysql-backend --timeout=180s

echo ">>> Petclinic – ConfigMap / Deployment / Service"
kubectl apply -f petclinic/petclinic-configmap.yaml
kubectl apply -f petclinic/petclinic-deployment.yaml
kubectl apply -f petclinic/petclinic-service.yaml

echo ">>> Attente démarrage Petclinic..."
kubectl -n ${NAMESPACE} rollout status deploy/petclinic-deployment --timeout=180s

echo ">>> DONE !"
echo ">>> Accès : kubectl -n ${NAMESPACE} port-forward svc/petclinic-service 8080:80"