(* ============================================================================
   PROJETO: Sistema de Tratamento de Água por Osmose Reversa Modular (1 ou 2 ORs)
   AUTOR: Jefferson Carlos B. dos Santos
   NORMA: IEC 61131-3 (Texto Estruturado - ST)
   DESCRIÇÃO: Lógica padronizada parametrizável via IHM sem alteração de código.
============================================================================ *)

PROGRAM PRG_OsmoseReversa_Modular
VAR
    // --- PARÂMETROS CONFIGURÁVEIS VIA IHM ---
    CFG_QTD_OR          : INT := 2;         // 1 = Planta com 1 OR | 2 = Planta com 2 ORs
    T_ALT_PRE           : TIME := T#12H;    // Tempo de alternância bombas pré-tratamento
    T_CICLO_OR          : TIME := T#6H;     // Ciclo de produção por unidade OR (retentivo)
    SP_CONDUT_MAX       : REAL := 20.0;     // Setpoint máximo de condutividade (µS/cm)
    T_MAX_OCIOSO        : TIME := T#4H;     // Tempo máximo parada antes de recircular
    T_DURACAO_REC       : TIME := T#10M;    // Duração do ciclo de recirculação por ociosidade
    T_ALT_LOOP          : TIME := T#8H;     // Tempo de alternância bombas loop distribuição
    T_FLUSH_INICIAL     : TIME := T#60S;    // Tempo de limpeza inicial na partida

    // --- ENTRADAS DIGITAIS (DI) ---
    DI_Emergencia_OK    : BOOL;             // Relé de segurança OK
    DI_Pulmao_Alto      : BOOL;             // Nível Alto Tanque Pulmão
    DI_Pulmao_Interm    : BOOL;             // Nível Intermediário Tanque Pulmão
    DI_Pulmao_Baixo     : BOOL;             // Nível Baixo Tanque Pulmão (Crítico)
    DI_Tratado_Alto     : BOOL;             // Nível Alto Tanque Água Tratada (Cheio)
    DI_Tratado_Baixo    : BOOL;             // Nível Baixo Tanque Água Tratada
    DI_Retrolavagem_Atv : BOOL;             // Filtros FRP em ciclo de retrolavagem
    DI_Falha_Pre_01     : BOOL;             // Falha térmica Bomba Pré-Tratamento 01
    DI_Falha_Pre_02     : BOOL;             // Falha térmica Bomba Pré-Tratamento 02
    DI_Falha_OR_01      : BOOL;             // Falha térmica/pressão OR-01
    DI_Falha_OR_02      : BOOL;             // Falha térmica/pressão OR-02
    DI_Falha_Loop_01    : BOOL;             // Falha térmica Bomba Loop 01
    DI_Falha_Loop_02    : BOOL;             // Falha térmica Bomba Loop 02
    DI_Reset_Falhas     : BOOL;             // Botão Reset / Silenciar Alarme

    // --- ENTRADAS ANALÓGICAS (AI) ---
    AI_Condut_OR_01     : REAL;             // Leitura Condutividade OR-01 (µS/cm)
    AI_Condut_OR_02     : REAL;             // Leitura Condutividade OR-02 (µS/cm)

    // --- SAÍDAS DIGITAIS (DO) ---
    DO_SV_Entrada       : BOOL;             // Válvula Solenoide Abastecimento Tanque Pulmão
    DO_B_Pre_01         : BOOL;             // Bomba Pré-Tratamento 01
    DO_B_Pre_02         : BOOL;             // Bomba Pré-Tratamento 02
    DO_B_OR_01          : BOOL;             // Bomba Alta Pressão OR-01
    DO_B_OR_02          : BOOL;             // Bomba Alta Pressão OR-02
    DO_SV_Prod_01       : BOOL;             // Solenoide Permeado -> Tanque Tratado (OR-01)
    DO_SV_Rec_01        : BOOL;             // Solenoide Permeado -> Tanque Pulmão (OR-01)
    DO_SV_Prod_02       : BOOL;             // Solenoide Permeado -> Tanque Tratado (OR-02)
    DO_SV_Rec_02        : BOOL;             // Solenoide Permeado -> Tanque Pulmão (OR-02)
    DO_B_Loop_01        : BOOL;             // Bomba Loop Distribuição 01
    DO_B_Loop_02        : BOOL;             // Bomba Loop Distribuição 02
    DO_Alarme_Sonoro    : BOOL;             // Sirene de Alarme Geral

    // --- VARIÁVEIS INTERNAS E MÁQUINA DE ESTADOS ---
    Falha_Falta_Agua    : BOOL := FALSE;    // Trava de segurança por nível baixo
    Bloqueio_Geral_OR   : BOOL := FALSE;    // Bloqueio imediato das ORs
    Estado_OR           : INT := 0;         // 0:Bloq | 1:Standby | 2:Flush | 3:Prod | 4:RecOcioso | 5:DesvioCond
    OR_Titular          : INT := 1;         // 1 = OR-01 ativa | 2 = OR-02 ativa
    Pre_Titular         : INT := 1;         // 1 = Bomba Pré 01 | 2 = Bomba Pré 02
    Loop_Titular        : INT := 1;         // 1 = Bomba Loop 01 | 2 = Bomba Loop 02

    // --- TEMPORIZADORES ---
    TON_Debounce_Baixo  : TON;              // Filtro de 3s para nível baixo pulmão
    TON_Alt_Pre         : TON;              // Temporizador alternância pré-tratamento
    TON_Alt_Loop        : TON;              // Temporizador alternância loop distribuição
    TON_Flush           : TON;              // Temporizador de flush inicial
    TON_Rec_Ocioso      : TON;              // Temporizador duração recirculação por ociosidade
    T_Acumulado_Ciclo   : TIME := T#0S;     // Cronômetro RETENTIVO ciclo 6h
    T_Acumulado_Ocioso  : TIME := T#0S;     // Cronômetro ociosidade da OR
    Pulso_1s            : BOOL;             // Base de tempo 1 segundo (clock do CLP)
    Pulso_1s_Ant        : BOOL;             // Detecção de borda de subida
    Borda_1s            : BOOL;
    Demanda_Pre         : BOOL;             // Pedido de acionamento do pré-tratamento
    Condut_Ativa        : REAL;             // Condutividade da unidade em operação
    Falha_OR_Ativa      : BOOL;             // Falha da unidade em operação
END_VAR

// ============================================================================
// 0. BASE DE TEMPO DE 1 SEGUNDO (PARA CONTADORES RETENTIVOS)
// ============================================================================
Borda_1s := Pulso_1s AND NOT Pulso_1s_Ant;
Pulso_1s_Ant := Pulso_1s;

// ============================================================================
// 1. CONTROLE DO TANQUE PULMÃO E FALTA D'ÁGUA
// ============================================================================
// Controle de enchimento por histerese (Intermediário liga, Alto desliga)
IF NOT DI_Pulmao_Interm AND NOT DI_Pulmao_Alto THEN
    DO_SV_Entrada := TRUE;
ELSIF DI_Pulmao_Alto THEN
    DO_SV_Entrada := FALSE;
END_IF;

// Detecção de Nível Baixo (Falta d'Água) com debounce de 3 segundos
TON_Debounce_Baixo(IN := NOT DI_Pulmao_Baixo, PT := T#3S);
IF TON_Debounce_Baixo.Q THEN
    Falha_Falta_Agua := TRUE;
END_IF;

// Rearme automático somente ao atingir novamente o Nível Alto
IF Falha_Falta_Agua AND DI_Pulmao_Alto THEN
    Falha_Falta_Agua := FALSE;
END_IF;

// ============================================================================
// 2. MASCARAMENTO DE SEGURANÇA (CONFIGURAÇÃO 1 OU 2 OSMOSES)
// ============================================================================
IF CFG_QTD_OR <= 1 THEN
    OR_Titular := 1;            // Força operação exclusiva na OR-01
    DI_Falha_OR_02 := FALSE;    // Mascara falhas da OR-02
END_IF;

// ============================================================================
// 3. INTERTRAVAMENTO GLOBAL E MÁQUINA DE ESTADOS DAS OSMOSES
// ============================================================================
Bloqueio_Geral_OR := (NOT DI_Emergencia_OK) OR Falha_Falta_Agua OR DI_Retrolavagem_Atv;

// Seleciona leitura da unidade titular
IF OR_Titular = 1 THEN
    Condut_Ativa   := AI_Condut_OR_01;
    Falha_OR_Ativa := DI_Falha_OR_01;
ELSE
    Condut_Ativa   := AI_Condut_OR_02;
    Falha_OR_Ativa := DI_Falha_OR_02;
END_IF;

// Comutação imediata em caso de falha da OR titular (se planta tiver 2 ORs)
IF Falha_OR_Ativa AND (CFG_QTD_OR = 2) THEN
    IF OR_Titular = 1 AND NOT DI_Falha_OR_02 THEN
        OR_Titular := 2;
        T_Acumulado_Ciclo := T#0S;
    ELSIF OR_Titular = 2 AND NOT DI_Falha_OR_01 THEN
        OR_Titular := 1;
        T_Acumulado_Ciclo := T#0S;
    ELSE
        Bloqueio_Geral_OR := TRUE; // Ambas em falha
    END_IF;
ELSIF Falha_OR_Ativa AND (CFG_QTD_OR = 1) THEN
    Bloqueio_Geral_OR := TRUE;
END_IF;

// Máquina de Estados Principal
IF Bloqueio_Geral_OR THEN
    Estado_OR := 0; // ESTADO 0: BLOQUEADO / SEGURANÇA
END_IF;

CASE Estado_OR OF
    0: // ESTADO 0: BLOQUEADO / SEGURANÇA
        DO_B_OR_01 := FALSE; DO_B_OR_02 := FALSE;
        DO_SV_Prod_01 := FALSE; DO_SV_Rec_01 := FALSE;
        DO_SV_Prod_02 := FALSE; DO_SV_Rec_02 := FALSE;
        TON_Flush(IN := FALSE);
        TON_Rec_Ocioso(IN := FALSE);
        IF NOT Bloqueio_Geral_OR THEN
            Estado_OR := 1;
        END_IF;

    1: // ESTADO 1: STANDBY (EM ESPERA)
        DO_B_OR_01 := FALSE; DO_B_OR_02 := FALSE;
        DO_SV_Prod_01 := FALSE; DO_SV_Rec_01 := FALSE;
        DO_SV_Prod_02 := FALSE; DO_SV_Rec_02 := FALSE;
        
        // Contagem de tempo parado (ociosidade)
        IF Borda_1s THEN
            T_Acumulado_Ocioso := T_Acumulado_Ocioso + T#1S;
        END_IF;

        // Prioridade 1: Recirculação por ociosidade (mesmo com tanque tratado cheio)
        IF T_Acumulado_Ocioso >= T_MAX_OCIOSO THEN
            Estado_OR := 4;
        // Prioridade 2: Demanda de produção (tanque tratado não está cheio)
        ELSIF NOT DI_Tratado_Alto THEN
            Estado_OR := 2;
        END_IF;

    2: // ESTADO 2: FLUSH INICIAL (LIMPEZA DE PARTIDA)
        T_Acumulado_Ocioso := T#0S;
        TON_Flush(IN := TRUE, PT := T_FLUSH_INICIAL);

        IF OR_Titular = 1 THEN
            DO_B_OR_01 := TRUE; DO_SV_Rec_01 := TRUE; DO_SV_Prod_01 := FALSE;
            DO_B_OR_02 := FALSE; DO_SV_Rec_02 := FALSE; DO_SV_Prod_02 := FALSE;
        ELSE
            DO_B_OR_02 := TRUE; DO_SV_Rec_02 := TRUE; DO_SV_Prod_02 := FALSE;
            DO_B_OR_01 := FALSE; DO_SV_Rec_01 := FALSE; DO_SV_Prod_01 := FALSE;
        END_IF;

        IF DI_Tratado_Alto THEN
            TON_Flush(IN := FALSE);
            Estado_OR := 1;
        ELSIF TON_Flush.Q AND (Condut_Ativa <= SP_CONDUT_MAX) THEN
            TON_Flush(IN := FALSE);
            Estado_OR := 3;
        END_IF;

    3: // ESTADO 3: PRODUÇÃO NORMAL (CICLO 6H RETENTIVO)
        IF OR_Titular = 1 THEN
            DO_B_OR_01 := TRUE; DO_SV_Prod_01 := TRUE; DO_SV_Rec_01 := FALSE;
        ELSE
            DO_B_OR_02 := TRUE; DO_SV_Prod_02 := TRUE; DO_SV_Rec_02 := FALSE;
        END_IF;

        // Acumula tempo retentivo de produção
        IF Borda_1s THEN
            T_Acumulado_Ciclo := T_Acumulado_Ciclo + T#1S;
        END_IF;

        // Verificações de transição
        IF Condut_Ativa > SP_CONDUT_MAX THEN
            Estado_OR := 5; // Desvia imediatamente por alta condutividade
        ELSIF DI_Tratado_Alto THEN
            Estado_OR := 1; // Pausa produção sem zerar T_Acumulado_Ciclo
        ELSIF (T_Acumulado_Ciclo >= T_CICLO_OR) AND (CFG_QTD_OR = 2) THEN
            T_Acumulado_Ciclo := T#0S;
            IF OR_Titular = 1 THEN OR_Titular := 2; ELSE OR_Titular := 1; END_IF;
            Estado_OR := 2; // Inicia flush na nova unidade titular
        END_IF;

    4: // ESTADO 4: RECIRCULAÇÃO POR OCIOSIDADE (IGNORA NÍVEL TANQUE TRATADO)
        TON_Rec_Ocioso(IN := TRUE, PT := T_DURACAO_REC);

        IF OR_Titular = 1 THEN
            DO_B_OR_01 := TRUE; DO_SV_Rec_01 := TRUE; DO_SV_Prod_01 := FALSE;
        ELSE
            DO_B_OR_02 := TRUE; DO_SV_Rec_02 := TRUE; DO_SV_Prod_02 := FALSE;
        END_IF;

        IF TON_Rec_Ocioso.Q THEN
            TON_Rec_Ocioso(IN := FALSE);
            T_Acumulado_Ocioso := T#0S;
            Estado_OR := 1;
        END_IF;

    5: // ESTADO 5: DESVIO POR ALTA CONDUTIVIDADE
        IF OR_Titular = 1 THEN
            DO_B_OR_01 := TRUE; DO_SV_Prod_01 := FALSE; DO_SV_Rec_01 := TRUE;
        ELSE
            DO_B_OR_02 := TRUE; DO_SV_Prod_02 := FALSE; DO_SV_Rec_02 := TRUE;
        END_IF;

        IF DI_Tratado_Alto THEN
            Estado_OR := 1;
        ELSIF Condut_Ativa <= SP_CONDUT_MAX THEN
            Estado_OR := 3; // Normalizou, retorna à produção
        END_IF;
END_CASE;

// ============================================================================
// 4. CONTROLE DO PRÉ-TRATAMENTO E RETROLAVAGEM
// ============================================================================
Demanda_Pre := ((Estado_OR >= 2) OR DI_Retrolavagem_Atv) AND NOT Falha_Falta_Agua AND DI_Emergencia_OK;

// Alternância de bombas do pré-tratamento
TON_Alt_Pre(IN := Demanda_Pre, PT := T_ALT_PRE);
IF TON_Alt_Pre.Q THEN
    TON_Alt_Pre(IN := FALSE);
    IF Pre_Titular = 1 THEN Pre_Titular := 2; ELSE Pre_Titular := 1; END_IF;
END_IF;

// Failover automático por falha térmica
IF (Pre_Titular = 1) AND DI_Falha_Pre_01 AND NOT DI_Falha_Pre_02 THEN Pre_Titular := 2; END_IF;
IF (Pre_Titular = 2) AND DI_Falha_Pre_02 AND NOT DI_Falha_Pre_01 THEN Pre_Titular := 1; END_IF;

DO_B_Pre_01 := Demanda_Pre AND (Pre_Titular = 1) AND NOT DI_Falha_Pre_01;
DO_B_Pre_02 := Demanda_Pre AND (Pre_Titular = 2) AND NOT DI_Falha_Pre_02;

// ============================================================================
// 5. LOOP DE DISTRIBUIÇÃO (ALTERNÂNCIA INDEPENDENTE)
// ============================================================================
TON_Alt_Loop(IN := (DI_Tratado_Baixo AND DI_Emergencia_OK), PT := T_ALT_LOOP);
IF TON_Alt_Loop.Q THEN
    TON_Alt_Loop(IN := FALSE);
    IF Loop_Titular = 1 THEN Loop_Titular := 2; ELSE Loop_Titular := 1; END_IF;
END_IF;

IF (Loop_Titular = 1) AND DI_Falha_Loop_01 AND NOT DI_Falha_Loop_02 THEN Loop_Titular := 2; END_IF;
IF (Loop_Titular = 2) AND DI_Falha_Loop_02 AND NOT DI_Falha_Loop_01 THEN Loop_Titular := 1; END_IF;

DO_B_Loop_01 := DI_Tratado_Baixo AND DI_Emergencia_OK AND (Loop_Titular = 1) AND NOT DI_Falha_Loop_01;
DO_B_Loop_02 := DI_Tratado_Baixo AND DI_Emergencia_OK AND (Loop_Titular = 2) AND NOT DI_Falha_Loop_02;

// ============================================================================
// 6. ALARME SONORO GERAL
// ============================================================================
DO_Alarme_Sonoro := Falha_Falta_Agua OR DI_Falha_Pre_01 OR DI_Falha_Pre_02 OR 
                    DI_Falha_OR_01 OR DI_Falha_OR_02 OR DI_Falha_Loop_01 OR DI_Falha_Loop_02;

END_PROGRAM
