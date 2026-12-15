trigger AtribuirPermissionSetNovoUsuario on User (after insert) {
    AtribuirPermissionSetNovoUsuario.atribuirPermissionSet(Trigger.new);
}