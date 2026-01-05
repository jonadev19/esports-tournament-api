import type { ITeamRepository, ITeamMemberRepository, IUserRepository } from '../../domain/index.ts';
import type { TeamMember, MemberRole } from '../../domain/entities/Team.ts';
import { TeamNotFoundError, UserNotFoundError, PlayerAlreadyInTeamError, ValidationError } from '../../domain/errors/TeamErrors.ts';

export interface AddTeamMemberInput {
  teamId: string;
  userId: number;
  gamePlayerId: string;
  role?: MemberRole;
}

export interface AddTeamMemberOutput {
  member: TeamMember;
  teamName: string;
}

export class AddTeamMemberUseCase {
  constructor(
    private teamRepository: ITeamRepository,
    private teamMemberRepository: ITeamMemberRepository,
    private userRepository: IUserRepository
  ) {}

  async execute(input: AddTeamMemberInput): Promise<AddTeamMemberOutput> {
    // Validaciones básicas
    if (!input.userId || !input.gamePlayerId) {
      throw new ValidationError('Los campos user_id y game_player_id son requeridos');
    }

    // Verificar que el equipo existe
    const team = await this.teamRepository.findById(input.teamId);
    if (!team) {
      throw new TeamNotFoundError();
    }

    // Verificar que el usuario existe
    const userExists = await this.userRepository.exists(input.userId);
    if (!userExists) {
      throw new UserNotFoundError();
    }

    // Verificar que el jugador no esté activo en otro equipo
    const activeStatus = await this.teamMemberRepository.isPlayerActiveInAnyTeam(input.userId);
    if (activeStatus.isActive) {
      throw new PlayerAlreadyInTeamError(activeStatus.teamName!, activeStatus.teamTag!);
    }

    // Añadir al jugador al equipo
    const member = await this.teamMemberRepository.add({
      teamId: team.id,
      userId: input.userId,
      gamePlayerId: input.gamePlayerId,
      role: input.role || 'player'
    });

    return { member, teamName: team.name };
  }
}
