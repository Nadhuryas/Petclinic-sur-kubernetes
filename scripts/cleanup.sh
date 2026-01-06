#!/bin/bash
# cleanup.sh  (script perso pour tout virer)

namespace=petclinic-dev
registry=192.168.56.10:5000
img=spring-petclinic

echo "=== nettoyage petclinic ==="
echo

echo "1. suppression depl/services secrets etc."
kubectl delete deployment petclinic-deployment -n $namespace --ignore-not-found
kubectl delete svc petclinic-service      -n $namespace --ignore-not-found
kubectl delete cm petclinic-config        -n $namespace --ignore-not-found
kubectl delete deployment mysql-deployment -n $namespace --ignore-not-found
kubectl delete svc mysql-service        -n $namespace --ignore-not-found
kubectl delete secret mysql-secret      -n $namespace --ignore-not-found

echo
echo "2. on attend 5s que les pods meurent"
sleep 5

echo "3. suppression pvc mysql"
kubectl delete pvc mysql-pvc -n $namespace --ignore-not-found

echo
echo "4. namespace ?"
read -p "supprimer le namespace $namespace aussi ? [o/N] " ok
if [[ $ok == "o" || $ok == "O" ]]; then
    kubectl delete namespace $namespace --ignore-not-found
fi

echo
echo "5. images docker"
read -p "virer les images docker locales ? [o/N] " ok
if [[ $ok == "o" || $ok == "O" ]]; then
    docker rmi $img:1.0 2>/dev/null || true
    docker rmi $img:latest 2>/dev/null || true
    docker rmi $registry/$img:1.0 2>/dev/null || true
    docker rmi $registry/$img:latest 2>/dev/null || true
    docker container prune -f
    docker image prune -f
fi

echo
echo "6. fichiers temp"
read -p "supprimer spring-petclinic/ et Dockerfile ? [o/N] " ok
if [[ $ok == "o" || $ok == "O" ]]; then
    rm -rf spring-petclinic Dockerfile
fi

echo
echo "=== c'est fini ==="
echo "verif:"
kubectl get all -n $namespace 2>/dev/null || echo "rien trouve"
docker images | grep $img || echo "plus d'images"