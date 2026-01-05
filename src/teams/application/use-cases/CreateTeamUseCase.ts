import type { ITeamRepository, IUserRepository } from '../../domain/index.ts';
import type { Team } from '../../domain/entities/Team.ts';
import { TeamAlreadyExistsError, UserNotFoundError, ValidationError } from '../../domain/errors/TeamErrors.ts';

export interface CreateTeamInput {
  name: string;
  tag: string;
  logoUrl?: string;
  ownerId: number;
}

export interface CreateTeamOutput {
  team: Team;
}

export class CreateTeamUseCase {
  constructor(
    private teamRepository: ITeamRepository,
    private userRepository: IUserRepository
  ) {}

  async execute(input: CreateTeamInput): Promise<CreateTeamOutput> {
    // Validaciones
    if (!input.name || !input.tag || !input.ownerId) {
      throw new ValidationError('Los campos name, tag y owner_id son requeridos');
    }

    // Verificar que el usuario existe
    const userExists = await this.userRepository.exists(input.ownerId);
    if (!userExists) {
      throw new UserNotFoundError();
    }

    // Verificar unicidad del nombre
    const nameExists = await this.teamRepository.existsByName(input.name);
    if (nameExists) {
      throw new TeamAlreadyExistsError('name');
    }

    // Verificar unicidad del tag
    const tagExists = await this.teamRepository.existsByTag(input.tag);
    if (tagExists) {
      throw new TeamAlreadyExistsError('tag');
    }

    // Crear el equipo
    const team = await this.teamRepository.create({
      name: input.name,
      tag: input.tag,
      logoUrl: input.logoUrl,
      ownerId: input.ownerId
    });

    return { team };
  }
}
