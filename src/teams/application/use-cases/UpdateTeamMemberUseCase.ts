import type { ITeamMemberRepository } from '../../domain/index.ts';
import type { TeamMember, MemberRole } from '../../domain/entities/Team.ts';
import { TeamMemberNotFoundError, PlayerAlreadyInTeamError, ValidationError } from '../../domain/errors/TeamErrors.ts';

export interface UpdateTeamMemberInput {
  teamId: string;
  memberId: number;
  gamePlayerId?: string;
  role?: MemberRole;
  isActive?: boolean;
}

export interface UpdateTeamMemberOutput {
  member: TeamMember;
}

export class UpdateTeamMemberUseCase {
  constructor(private teamMemberRepository: ITeamMemberRepository) {}

  async execute(input: UpdateTeamMemberInput): Promise<UpdateTeamMemberOutput> {
    const { teamId, memberId, ...updates } = input;

    if (Object.keys(updates).length === 0) {
      throw new ValidationError('No hay campos para actualizar');
    }

    // Verificar que el miembro existe
    const existingMember = await this.teamMemberRepository.findByIdAndTeam(memberId, teamId);
    if (!existingMember) {
      throw new TeamMemberNotFoundError();
    }

    // Si se está reactivando, verificar que no esté en otro equipo
    if (updates.isActive === true && !existingMember.isActive) {
      const activeStatus = await this.teamMemberRepository.isPlayerActiveInAnyTeam(
        existingMember.userId,
        memberId
      );
      if (activeStatus.isActive) {
        throw new PlayerAlreadyInTeamError(activeStatus.teamName!, activeStatus.teamTag!);
      }
    }

    const member = await this.teamMemberRepository.update(memberId, updates);
    
    if (!member) {
      throw new TeamMemberNotFoundError();
    }

    return { member };
  }
}
