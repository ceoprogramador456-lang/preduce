
DELIMITER $$

DROP PROCEDURE IF EXISTS verificar_conta;
CREATE PROCEDURE verificar_conta(IN p_conta_num INT)
BEGIN
    DECLARE v_count INT;
    
    SELECT COUNT(*) INTO v_count
    FROM conta
    WHERE numero = p_conta_num;

    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Conta não encontrada';
    END IF;
END$$

DROP PROCEDURE IF EXISTS verificar_saldo;
CREATE PROCEDURE verificar_saldo(IN p_conta_num INT, OUT p_saldo FLOAT)
BEGIN
    CALL verificar_conta(p_conta_num);

    SELECT saldo INTO p_saldo
    FROM conta
    WHERE numero = p_conta_num;
END$$

DELIMITER ;


DELIMITER $$

DROP PROCEDURE IF EXISTS criar_conta;
CREATE PROCEDURE criar_conta(IN p_cliente_id INT, IN p_tipo_conta ENUM('CC', 'CP'), OUT p_numero_conta INT)
BEGIN
    DECLARE tipo_id INT;

    SELECT id INTO tipo_id
    FROM tipo_conta
    WHERE tipo = p_tipo_conta
    LIMIT 1;

    INSERT INTO conta (tipo_conta_id, saldo, cliente_id) 
    VALUES (tipo_id, 0, p_cliente_id);

    SELECT LAST_INSERT_ID() INTO p_numero_conta;
END$$

DROP PROCEDURE IF EXISTS alterar_status_conta;
CREATE PROCEDURE alterar_status_conta(IN p_conta_num INT, IN p_novo_status ENUM('Ativa', 'Inativa'))
BEGIN
    CALL verificar_conta(p_conta_num);

    UPDATE conta 
    SET status = p_novo_status 
    WHERE numero = p_conta_num;

    CALL registrar_transacao('alteracao_status', 0, CONCAT('Status alterado para ', p_novo_status), p_conta_num);
END$$

DROP PROCEDURE IF EXISTS listar_contas_cliente;
CREATE PROCEDURE listar_contas_cliente(IN p_cliente_id INT)
BEGIN
    SELECT 
        c.numero AS numero_conta,
        tc.tipo AS tipo_conta,
        c.saldo,
        c.status
    FROM conta c
    JOIN tipo_conta tc ON c.tipo_conta_id = tc.id
    WHERE c.cliente_id = p_cliente_id;
END$$

DELIMITER ;

ALTER TABLE conta 
MODIFY COLUMN status ENUM('Ativa', 'Inativa') DEFAULT 'Ativa';


DELIMITER $$

DROP PROCEDURE IF EXISTS registrar_transacao;
CREATE PROCEDURE registrar_transacao(
    IN p_tipo ENUM('saque', 'deposito', 'transferencia', 'alteracao_status', 'delecao_conta'), 
    IN p_valor FLOAT, 
    IN p_descricao VARCHAR(255), 
    IN p_conta_num INT
)
BEGIN
    INSERT INTO transacoes (tipo, valor, descricao, conta_num) 
    VALUES (p_tipo, p_valor, p_descricao, p_conta_num);
END$$

DROP PROCEDURE IF EXISTS depositar;
CREATE PROCEDURE depositar(IN p_conta_num INT, IN p_valor FLOAT)
BEGIN
    CALL verificar_conta(p_conta_num);

    IF p_valor <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Valor de depósito inválido';
    END IF;

    UPDATE conta 
    SET saldo = saldo + p_valor 
    WHERE numero = p_conta_num;

    CALL registrar_transacao('deposito', p_valor, 'Depósito realizado', p_conta_num);
END$$

DROP PROCEDURE IF EXISTS sacar;
CREATE PROCEDURE sacar(IN p_conta_num INT, IN p_valor FLOAT)
BEGIN
    DECLARE saldo_atual FLOAT;

    CALL verificar_conta(p_conta_num);

    IF p_valor <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Valor de saque inválido';
    END IF;

    SELECT saldo INTO saldo_atual 
    FROM conta 
    WHERE numero = p_conta_num;

    IF saldo_atual >= p_valor THEN
        START TRANSACTION;

        UPDATE conta 
        SET saldo = saldo - p_valor 
        WHERE numero = p_conta_num;

        CALL registrar_transacao('saque', p_valor, 'Saque realizado', p_conta_num);

        COMMIT;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo insuficiente';
    END IF;
END$$

DROP PROCEDURE IF EXISTS transferir;
CREATE PROCEDURE transferir(IN p_conta_origem INT, IN p_conta_destino INT, IN p_valor FLOAT)
BEGIN
    DECLARE saldo_origem FLOAT;

    CALL verificar_conta(p_conta_origem);
    CALL verificar_conta(p_conta_destino);

    IF p_valor <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Valor de transferência inválido';
    END IF;

    SELECT saldo INTO saldo_origem 
    FROM conta 
    WHERE numero = p_conta_origem;

    IF saldo_origem >= p_valor THEN
        START TRANSACTION;

        UPDATE conta 
        SET saldo = saldo - p_valor 
        WHERE numero = p_conta_origem;

        UPDATE conta 
        SET saldo = saldo + p_valor 
        WHERE numero = p_conta_destino;

        CALL registrar_transacao('transferencia', p_valor, 'Transferência realizada', p_conta_origem);
        CALL registrar_transacao('transferencia', p_valor, 'Transferência recebida', p_conta_destino);

        COMMIT;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo insuficiente';
    END IF;
END$$

DROP PROCEDURE IF EXISTS transferir_entre_contas_mesmo_cliente;
CREATE PROCEDURE transferir_entre_contas_mesmo_cliente(IN p_conta_origem INT, IN p_conta_destino INT, IN p_valor FLOAT)
BEGIN
    DECLARE saldo_origem FLOAT;
    DECLARE cliente_origem INT;
    DECLARE cliente_destino INT;

    CALL verificar_conta(p_conta_origem);
    CALL verificar_conta(p_conta_destino);

    SELECT cliente_id INTO cliente_origem 
    FROM conta 
    WHERE numero = p_conta_origem;

    SELECT cliente_id INTO cliente_destino 
    FROM conta 
    WHERE numero = p_conta_destino;

    IF cliente_origem != cliente_destino THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'As contas não pertencem ao mesmo cliente';
    END IF;

    SELECT saldo INTO saldo_origem 
    FROM conta 
    WHERE numero = p_conta_origem;

    IF saldo_origem >= p_valor THEN
        START TRANSACTION;

        UPDATE conta 
        SET saldo = saldo - p_valor 
        WHERE numero = p_conta_origem;

        UPDATE conta 
        SET saldo = saldo + p_valor 
        WHERE numero = p_conta_destino;

        CALL registrar_transacao('transferencia', p_valor, 'Transferência entre contas do mesmo cliente', p_conta_origem);
        CALL registrar_transacao('transferencia', p_valor, 'Transferência recebida', p_conta_destino);

        COMMIT;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo insuficiente';
    END IF;
END$$

DROP PROCEDURE IF EXISTS extrato_resumido;
CREATE PROCEDURE extrato_resumido(IN p_conta_num INT, IN p_limite INT)
BEGIN
    CALL verificar_conta(p_conta_num);

    SELECT 
        tipo, 
        valor, 
        data, 
        descricao
    FROM transacoes
    WHERE conta_num = p_conta_num
    ORDER BY data DESC
    LIMIT p_limite;
END$$

DROP PROCEDURE IF EXISTS total_movimentado;
CREATE PROCEDURE total_movimentado(IN p_conta_num INT, IN p_data_ini DATE, IN p_data_fim DATE)
BEGIN
    CALL verificar_conta(p_conta_num);

    SELECT 
        SUM(CASE WHEN tipo = 'deposito' THEN valor ELSE 0 END) AS total_depositos,
        SUM(CASE WHEN tipo = 'saque' THEN valor ELSE 0 END) AS total_saques,
        SUM(CASE WHEN tipo = 'transferencia' THEN valor ELSE 0 END) AS total_transferencias
    FROM transacoes
    WHERE conta_num = p_conta_num
      AND data BETWEEN p_data_ini AND p_data_fim;
END$$

DELIMITER ;

DELIMITER $$

DROP PROCEDURE IF EXISTS obter_dados_cliente;
CREATE PROCEDURE obter_dados_cliente(IN p_cliente_id INT)
BEGIN
    IF EXISTS (SELECT 1 FROM pessoa_fisica WHERE cliente_id = p_cliente_id) THEN
        SELECT 
            c.id AS cliente_id,
            pf.nome,
            pf.cpf,
            pf.data_nasc,
            pf.sexo,
            c.usuario,
            c.telefone,
            c.endereco
        FROM cliente c
        JOIN pessoa_fisica pf ON c.id = pf.cliente_id
        WHERE c.id = p_cliente_id;
    
    ELSEIF EXISTS (SELECT 1 FROM pessoa_juridica WHERE cliente_id = p_cliente_id) THEN
        SELECT 
            c.id AS cliente_id,
            pj.razao_social,
            pj.nome_fantasia,
            pj.cnpj,
            pj.fundacao,
            c.usuario,
            c.telefone,
            c.endereco
        FROM cliente c
        JOIN pessoa_juridica pj ON c.id = pj.cliente_id
        WHERE c.id = p_cliente_id;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cliente não encontrado';
    END IF;
END$$

DELIMITER ;
