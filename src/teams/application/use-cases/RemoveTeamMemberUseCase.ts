import type { ITeamMemberRepository } from '../../domain/index.ts';
import { TeamMemberNotFoundError } from '../../domain/errors/TeamErrors.ts';

export interface RemoveTeamMemberInput {
  teamId: string;
  memberId: number;
}

export interface RemoveTeamMemberOutput {
  username: string;
  teamName: string;
  memberId: number;
}

export class RemoveTeamMemberUseCase {
  constructor(private teamMemberRepository: ITeamMemberRepository) {}

  async execute(input: RemoveTeamMemberInput): Promise<RemoveTeamMemberOutput> {
    const { teamId, memberId } = input;

    // Verificar que el miembro existe
    const member = await this.teamMemberRepository.findByIdAndTeam(memberId, teamId);
    if (!member) {
      throw new TeamMemberNotFoundError();
    }

    // Desactivar al miembro
    await this.teamMemberRepository.remove(memberId);

    return {
      username: member.username || 'Unknown',
      teamName: 'equipo',
      memberId
    };
  }
}
