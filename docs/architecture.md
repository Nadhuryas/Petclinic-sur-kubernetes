# 🏗️ Architecture Spring PetClinic sur Kubernetes

## Vue d'Ensemble

Ce projet déploie l'application **Spring PetClinic** sur un cluster Kubernetes avec une architecture multi-tiers hautement disponible.

**Objectifs :**
- ✅ Haute disponibilité (2 réplicas)
- ✅ Persistance des données (MySQL)
- ✅ Sécurité (Secrets + ConfigMaps)
- ✅ Scalabilité horizontale

---

## Diagramme d'Architecture

![Architecture Diagram](./screenshots/architecture-diagram.png)

### Légende

| Couleur | Composant | Description |
|---------|-----------|-------------|
| 🔵 | Utilisateur | Accès externe via navigateur |
| 🟢 | Service K8s | LoadBalancer / ClusterIP |
| 🟠 | Application | Pods Spring Boot (2 réplicas) |
| 🟣 | Base de données | Pod MySQL avec volume |
| 🟡 | ConfigMap | Configuration non sensible |
| 🔴 | Secret | Credentials sécurisés |
| 🟧 | PVC | Stockage persistant (10Gi) |

---

## Composants Principaux

### 1. Cluster Kubernetes

**Infrastructure :**
- **k8s-master** (192.168.56.10) - Control Plane
- **k8s-worker1** (192.168.56.11) - Worker Node
- **k8s-worker2** (192.168.56.12) - Worker Node

**Réseau :**
- Plugin : Calico
- Pod Network : 10.244.0.0/16
- Service Network : 10.96.0.0/12

### 2. Namespace : petclinic-dev

Isolation logique de toutes les ressources du projet.

### 3. Application PetClinic

**Deployment :** [`kubernetes/petclinic/petclinic-deployment.yaml`](../kubernetes/petclinic/petclinic-deployment.yaml)

- **Réplicas** : 2 (haute disponibilité)
- **Image** : petclinic:1.0
- **Port** : 8080
- **Resources** : 512Mi-1Gi RAM, 250m-500m CPU

**ConfigMap :** [`kubernetes/petclinic/petclinic-configmap.yaml`](../kubernetes/petclinic/petclinic-configmap.yaml)
- Configuration Spring Boot (profil MySQL, DB host)

**Service :** [`kubernetes/petclinic/petclinic-service.yaml`](../kubernetes/petclinic/petclinic-service.yaml)
- Type : NodePort
- Port : 80 → 8080
- NodePort : 30080

### 4. Base de Données MySQL

**Deployment :** [`kubernetes/mysql/mysql-deployment.yaml`](../kubernetes/mysql/mysql-deployment.yaml)

- **Image** : mysql:8.0
- **Port** : 3306
- **Resources** : 256Mi-512Mi RAM, 250m-500m CPU

**Secret :** [`kubernetes/mysql/mysql-secret.yaml`](../kubernetes/mysql/mysql-secret.yaml)
- Credentials MySQL (user, password)

**PVC :** [`kubernetes/mysql/mysql-pvc.yaml`](../kubernetes/mysql/mysql-pvc.yaml)
- **Storage** : 10Gi
- **AccessMode** : ReadWriteOnce
- **Mount** : /var/lib/mysql

**Service :** [`kubernetes/mysql/mysql-service.yaml`](../kubernetes/mysql/mysql-service.yaml)
- Type : ClusterIP (accès interne uniquement)
- Port : 3306

---

## Flux de Communication

### 1. Utilisateur → Application

```
Utilisateur (HTTP)
    ↓
NodePort Service (30080)
    ↓
Load Balancing (Round-Robin)
    ↓
Pod PetClinic #1 ou #2 (8080)
```

### 2. Application → Base de Données

```
Pod PetClinic
    ↓
Variables d'environnement (Secret + ConfigMap)
    ↓
Service DNS: mysql (3306)
    ↓
Pod MySQL
    ↓
PersistentVolume (/var/lib/mysql)
```

---

## Justification des Choix

### Pourquoi 2 réplicas pour PetClinic ?
- **Haute disponibilité** : Si un pod tombe, l'autre prend le relais
- **Zero downtime** : Déploiements sans interruption
- **Load balancing** : Distribution automatique du trafic

### Pourquoi NodePort ?
- Simple pour environnement local/dev
- Accès direct depuis l'extérieur du cluster
- Alternative production : Ingress avec TLS

### Pourquoi PersistentVolumeClaim ?
- **Persistance** : Données survivent aux redémarrages
- **Durabilité** : Protection contre la perte de données
- **Backups** : Facilite les sauvegardes

### Pourquoi Secrets + ConfigMaps ?
- **Sécurité** : Pas de credentials en clair
- **Flexibilité** : Changement sans rebuild
- **Best practices** : Séparation config/secrets

---

## Sécurité

### Implémenté
✅ Secrets Kubernetes pour credentials  
✅ ConfigMaps pour configuration  
✅ Service ClusterIP pour MySQL (non exposé)  
✅ Namespace isolation  
✅ Resource limits définis

### Recommandations Production
- Network Policies (isolation réseau)
- RBAC (contrôle d'accès)
- Pod Security Policies
- TLS/SSL avec Ingress + cert-manager
- Image scanning (Trivy, Clair)

---

## Scalabilité

### Horizontal Pod Autoscaler (HPA)

Pour scaler automatiquement selon la charge :

```bash
kubectl autoscale deployment petclinic -n petclinic-dev \
  --cpu-percent=70 \
  --min=2 \
  --max=5
```

### Monitoring

**Metrics Server** installé pour :
- Métriques CPU/RAM en temps réel
- Support HPA
- Dashboard Kubernetes

Commandes :
```bash
kubectl top nodes
kubectl top pods -n petclinic-dev
```

---

## Améliorations Possibles

### Court terme
- Ingress avec domaine personnalisé
- TLS/SSL avec cert-manager
- Network Policies

### Moyen terme
- StatefulSet pour MySQL (HA)
- Prometheus + Grafana (monitoring avancé)
- EFK Stack (logs centralisés)
- GitOps avec ArgoCD

### Long terme
- Service Mesh (Istio)
- Multi-cluster déploiement
- Cloud migration (EKS, GKE, AKS)

---

## Ressources

**Documentation officielle :**
- [Kubernetes](https://kubernetes.io/docs/)
- [Spring PetClinic](https://github.com/spring-projects/spring-petclinic)
- [MySQL on Kubernetes](https://kubernetes.io/docs/tasks/run-application/run-single-instance-stateful-application/)

**Fichiers de configuration :**
- [`/kubernetes`](../kubernetes/) - Tous les manifests YAML
- [`/docker`](../docker/) - Dockerfile
- [`/scripts`](../scripts/) - Scripts d'automatisation

### Stratégie de Stockage