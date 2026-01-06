#!/bin/bash

# Définition des variables
IMAGE_NAME="spring-petclinic"
DOCKER_USER="ambad925"
TAG="v1"
FULL_IMAGE_NAME="$DOCKER_USER/$IMAGE_NAME:$TAG"

echo "🚀 Démarrage du build de l'image : $FULL_IMAGE_NAME"

# 1. Build de l'image (depuis la racine du projet)
# On remonte d'un cran car le script est dans /scripts/
docker build -t $FULL_IMAGE_NAME -t $IMAGE_NAME:$TAG ..

# 2. Vérification du succès du build
if [ $? -eq 0 ]; then
    echo "✅ Build réussi !"
    echo "------------------------------------"
    docker images | grep $IMAGE_NAME
    echo "------------------------------------"
else
    echo "❌ Erreur lors du build de l'image."
    exit 1
fi

# 3. Message pour l'étape suivante
echo "💡 Pour envoyer l'image sur Docker Hub, utilisez : docker push $FULL_IMAGE_NAME"