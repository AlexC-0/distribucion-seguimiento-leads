"""Live Dev Hub proof for an isolated target; aliases never establish isolation."""
from datetime import date
import re


def require(value, message):
    if not value:
        raise RuntimeError(message)


def sf_id(value):
    require(isinstance(value, str) and re.fullmatch(r'[A-Za-z0-9]{15}(?:[A-Za-z0-9]{3})?', value), 'Identificador de validación no válido.')
    return value


def verify_isolated(config, organization, shared, query):
    require(config.get('environment') == 'scratch-validation', 'Falta identificar el entorno aislado.')
    require(config.get('sharedDevelopment') is False, 'El destino aislado no puede declararse compartido.')
    shared_id = sf_id(shared.get('organizationId'))
    org_id = sf_id(organization['Id'])
    require(org_id[:15] != shared_id[:15], 'El destino aislado coincide con la organización compartida.')
    require(config.get('sharedOrganizationId') == shared_id, 'La referencia compartida no coincide.')
    hub = config.get('devHub', {})
    require(hub.get('alias') == shared.get('alias') and hub.get('organizationId') == shared_id,
            'El Dev Hub no coincide con la Developer Edition expresamente designada.')
    actual_hub = query(hub['alias'], 'SELECT Id,OrganizationType,IsSandbox FROM Organization')[0]
    require(actual_hub['Id'] == shared_id and actual_hub['OrganizationType'] == 'Developer Edition' and not actual_hub['IsSandbox'],
            'Identidad o edición del Dev Hub incorrecta.')
    info_id = sf_id(config.get('scratchOrgInfoId'))
    rows = query(hub['alias'], "SELECT Id,ScratchOrg,Status,Edition,ExpirationDate,OrgName,DurationDays FROM ScratchOrgInfo WHERE Id='" + info_id + "'")
    require(len(rows) == 1, 'No se encuentra la creación del destino en el Dev Hub designado.')
    proof = rows[0]
    require(sf_id(proof.get('ScratchOrg'))[:15] == org_id[:15], 'El registro del Dev Hub corresponde a otra organización.')
    require(proof.get('Status') == 'Active' and proof.get('Edition') == 'Enterprise' and proof.get('OrgName') == 'P09 Validation V1',
            'El destino no es la scratch org Enterprise activa del circuito de leads.')
    require(proof.get('DurationDays') == 30, 'La vigencia solicitada no es de 30 días.')
    require(proof.get('ExpirationDate') == config.get('expirationDate'), 'La caducidad registrada no coincide.')
    require(date.fromisoformat(proof['ExpirationDate']) >= date.today(), 'La scratch org ha caducado.')
    require(organization['OrganizationType'] == 'Enterprise Edition', 'Edición del destino aislado inesperada.')
    return proof
