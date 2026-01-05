export class TeamAlreadyExistsError extends Error {
  constructor(field: 'name' | 'tag') {
    super(`Ya existe un equipo con ese ${field}`);
    this.name = 'TeamAlreadyExistsError';
  }
}

export class TeamNotFoundError extends Error {
  constructor() {
    super('Equipo no encontrado');
    this.name = 'TeamNotFoundError';
  }
}

export class UserNotFoundError extends Error {
  constructor() {
    super('Usuario no encontrado');
    this.name = 'UserNotFoundError';
  }
}

export class PlayerAlreadyInTeamError extends Error {
  public teamName: string;
  public teamTag: string;

  constructor(teamName: string, teamTag: string) {
    super('El jugador ya está activo en otro equipo');
    this.name = 'PlayerAlreadyInTeamError';
    this.teamName = teamName;
    this.teamTag = teamTag;
  }
}

export class TeamMemberNotFoundError extends Error {
  constructor() {
    super('Miembro del equipo no encontrado');
    this.name = 'TeamMemberNotFoundError';
  }
}

export class ValidationError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'ValidationError';
  }
}
