-- Script para crear el endpoint POST /v1/reset-password en Oracle Cloud ORDS
-- Ejecutar completo con F5 (Ejecutar Script) en SQL Developer Web

BEGIN
  ORDS.DEFINE_TEMPLATE(
    p_module_name => 'catalogo.v1',
    p_pattern     => 'reset-password'
  );

  ORDS.DEFINE_HANDLER(
    p_module_name   => 'catalogo.v1',
    p_pattern       => 'reset-password',
    p_method        => 'POST',
    p_source_type   => ORDS.source_type_plsql,
    p_mimes_allowed => '',
    p_comments      => 'Restablecer contraseña de un usuario registrado',
    p_source        => q'[
      DECLARE
        v_body     CLOB := :body_text;
        v_email    VARCHAR2(150);
        v_password VARCHAR2(255);
        v_hash     VARCHAR2(255);
        v_id       NUMBER;
        v_name     VARCHAR2(100);
        v_rol      VARCHAR2(20);
      BEGIN
        OWA_UTIL.MIME_HEADER('application/json', TRUE);
        v_email    := LOWER(TRIM(JSON_VALUE(v_body, '$.email')));
        v_password := JSON_VALUE(v_body, '$.password');

        IF v_email IS NULL OR INSTR(v_email, '@') = 0 THEN
          :status_code := 400;
          HTP.PRN('{"ok":false,"error":"Escribe un correo electrónico válido."}');
          RETURN;
        END IF;

        IF v_password IS NULL OR LENGTH(v_password) < 8 THEN
          :status_code := 400;
          HTP.PRN('{"ok":false,"error":"La contraseña debe tener al menos 8 caracteres."}');
          RETURN;
        END IF;

        SELECT id_usuario, nombre, email, rol
          INTO v_id, v_name, v_email, v_rol
          FROM usuarios
         WHERE LOWER(email) = v_email
         FETCH FIRST 1 ROWS ONLY;

        SELECT RAWTOHEX(STANDARD_HASH(v_password, 'SHA256')) INTO v_hash FROM dual;

        UPDATE usuarios
           SET password_hash = v_hash
         WHERE id_usuario = v_id;

        COMMIT;

        :status_code := 200;
        HTP.PRN(
          JSON_OBJECT(
            'ok'   VALUE 'true' FORMAT JSON,
            'user' VALUE JSON_OBJECT(
              'id'    VALUE v_id,
              'name'  VALUE v_name,
              'email' VALUE v_email,
              'rol'   VALUE v_rol
            )
          )
        );
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          :status_code := 404;
          HTP.PRN('{"ok":false,"error":"No existe una cuenta registrada con ese correo."}');
        WHEN OTHERS THEN
          :status_code := 500;
          HTP.PRN(JSON_OBJECT('ok' VALUE 'false' FORMAT JSON, 'error' VALUE 'Error al actualizar la contraseña.'));
      END;
    ]'
  );

  ORDS.DEFINE_PARAMETER(
    p_module_name        => 'catalogo.v1',
    p_pattern            => 'reset-password',
    p_method             => 'POST',
    p_name               => 'X-ORDS-STATUS-CODE',
    p_bind_variable_name => 'status_code',
    p_source_type        => 'HEADER',
    p_param_type         => 'INT',
    p_access_method      => 'OUT'
  );

  COMMIT;
END;
/
