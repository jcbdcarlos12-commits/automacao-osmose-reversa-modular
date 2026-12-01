# 💧 Automação Industrial — Sistema de Osmose Reversa Modular (1 ou 2 Unidades)

Projeto elétrico e arquitetura de controle em **Texto Estruturado (IEC 61131-3)** para estações industriais de tratamento de água por Osmose Reversa (OR), projetado com foco em **padronização, escalabilidade e segurança operacional**.

## 🎯 Objetivo do Projeto
Desenvolver uma base única de hardware (painel elétrico) e software (CLP/IHM) capaz de operar instalações com **1 ou 2 unidades de osmose reversa** a partir de uma simples parametrização na IHM (`CFG_QTD_OR`), eliminando retrabalho de engenharia elétrica e reescrita de código em novas implantações.

## ⚙️ Arquitetura do Processo e Lógica de Controle

1. **Tanque Pulmão e Proteção contra Trabalho a Seco:**
   - Controle de enchimento por histerese em 3 níveis (Intermediário aciona `SV_Entrada`; Alto interrompe).
   - Parada geral imediata das bombas e disparo de alarme sonoro em caso de Nível Baixo, com rearme automático condicionado à recuperação total até o Nível Alto.
2. **Pré-Tratamento e Retrolavagem (Filtros FRP + Salmoura):**
   - Alternância temporizada ajustável entre duas bombas com comutação automática em caso de falha térmica (*failover*).
   - Sincronismo de retrolavagem: aciona uma bomba do pré-tratamento para alimentar o ciclo e bloqueia imediatamente a partida das osmoses durante o descarte.
3. **Osmose Reversa, Qualidade e Recirculação Anti-Estagnação:**
   - **Alternância Cíclica Retentiva:** Revezamento de 6 horas entre OR-01 e OR-02; em caso de pausa por tanque cheio ou retrolavagem, o cronômetro retém o tempo decorrido e retoma exatamente de onde parou.
   - **Controle de Condutividade:** Direcionamento automático do permeado via solenoides (`SV_Prod` para o tanque tratado quando dentro do setpoint; `SV_Rec` de volta ao tanque pulmão em caso de alta condutividade).
   - **Recirculação por Ociosidade:** Partida programada após período de inatividade para preservar as membranas, ignorando o sinal de tanque tratado cheio, mas respeitando todos os intertravamentos de segurança.
4. **Armazenamento e Loop de Distribuição:**
   - Operação contínua com alternância independente do pré-tratamento e proteção por nível baixo do tanque tratado.

## 📂 Estrutura do Repositório
- `controle_osmose_reversa.st` — Código-fonte completo em Texto Estruturado (IEC 61131-3) com máquina de estados e intertravamentos.
- `docs/` — Matriz de Intertravamentos (Causa x Efeito), Tabela de Parâmetros da IHM e Diagrama de Estados.
## 📄 Apresentação Técnica e Diagramas

👉 **[Clique aqui para abrir ou baixar o Estudo de Caso Completo em PDF](Estudo_de_Caso_Osmose_Reversa.pdf)**

### 1. Matriz de Intertravamentos (Causa x Efeito)
![Matriz de Intertravamentos](Matriz%20de%20intertravamentos.png)

### 2. Parâmetros Configuráveis na IHM
![Parâmetros Configuráveis na IHM](Parâmetros%20configuráveis%20na%20IHM.png)

### 3. Máquina de Estados — Lógica do CLP
![Máquina de Estados](Máquina%20de%20estados%20—%20lógica%20do%20CLP.png)
---
**Autor:** Jefferson Carlos B. dos Santos  
*Consultor de Negócios e Tecnologia | Projetos Elétricos & Automação Industrial*
