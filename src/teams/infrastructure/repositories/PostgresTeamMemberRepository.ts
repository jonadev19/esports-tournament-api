import type { Pool } from 'pg';
import type { ITeamMemberRepository, AddMemberData, UpdateMemberData } from '../../domain/repositories/ITeamMemberRepository.ts';
import type { TeamMember, TeamMemberWithUser } from '../../domain/entities/Team.ts';

export class PostgresTeamMemberRepository implements ITeamMemberRepository {
  constructor(private pool: Pool) {}

  async add(data: AddMemberData): Promise<TeamMember> {
    const result = await this.pool.query(
      `INSERT INTO team_members (team_id, user_id, game_player_id, role)
       VALUES ($1, $2, $3, $4)
       RETURNING id, team_id, user_id, game_player_id, role, is_active, joined_at`,
      [data.teamId, data.userId, data.gamePlayerId, data.role]
    );

    return this.mapToEntity(result.rows[0]);
  }

  async findByTeamId(teamId: number, activeOnly = false): Promise<TeamMemberWithUser[]> {
    let query = `
      SELECT tm.id, tm.team_id, tm.user_id, tm.game_player_id, tm.role, 
             tm.is_active, tm.joined_at, tm.left_at,
             u.username, u.email, u.public_id as user_public_id
      FROM team_members tm
      LEFT JOIN users u ON tm.user_id = u.id
      WHERE tm.team_id = $1
    `;

    if (activeOnly) {
      query += ' AND tm.is_active = TRUE';
    }

    query += ' ORDER BY tm.joined_at DESC';

    const result = await this.pool.query(query, [teamId]);
    return result.rows.map(row => this.mapToEntityWithUser(row));
  }

  async findById(memberId: number): Promise<TeamMember | null> {
    const result = await this.pool.query(
      `SELECT id, team_id, user_id, game_player_id, role, is_active, joined_at, left_at
       FROM team_members WHERE id = $1`,
      [memberId]
    );

    return result.rows.length > 0 ? this.mapToEntity(result.rows[0]) : null;
  }

  async findByIdAndTeam(memberId: number, teamId: string): Promise<TeamMemberWithUser | null> {
    const result = await this.pool.query(
      `SELECT tm.*, t.name as team_name, u.username
       FROM team_members tm
       JOIN teams t ON tm.team_id = t.id
       LEFT JOIN users u ON tm.user_id = u.id
       WHERE tm.id = $1 AND (t.public_id::text = $2 OR t.id::text = $2)`,
      [memberId, teamId]
    );

    return result.rows.length > 0 ? this.mapToEntityWithUser(result.rows[0]) : null;
  }

  async update(memberId: number, data: UpdateMemberData): Promise<TeamMember | null> {
    const fields: string[] = [];
    const values: any[] = [];
    let paramCount = 1;

    if (data.gamePlayerId !== undefined) {
      fields.push(`game_player_id = $${paramCount}`);
      values.push(data.gamePlayerId);
      paramCount++;
    }

    if (data.role !== undefined) {
      fields.push(`role = $${paramCount}`);
      values.push(data.role);
      paramCount++;
    }

    if (data.isActive !== undefined) {
      fields.push(`is_active = $${paramCount}`);
      values.push(data.isActive);
      paramCount++;

      if (data.isActive === false) {
        fields.push(`left_at = CURRENT_TIMESTAMP`);
      }
    }

    if (fields.length === 0) {
      return null;
    }

    values.push(memberId);
    const query = `
      UPDATE team_members
      SET ${fields.join(', ')}
      WHERE id = $${paramCount}
      RETURNING *
    `;

    const result = await this.pool.query(query, values);
    return result.rows.length > 0 ? this.mapToEntity(result.rows[0]) : null;
  }

  async remove(memberId: number): Promise<boolean> {
    const result = await this.pool.query(
      `UPDATE team_members
       SET is_active = FALSE, left_at = CURRENT_TIMESTAMP
       WHERE id = $1`,
      [memberId]
    );
    return result.rowCount !== null && result.rowCount > 0;
  }

  async isPlayerActiveInAnyTeam(userId: number, excludeMemberId?: number): Promise<{ isActive: boolean; teamName?: string; teamTag?: string }> {
    let query = `
      SELECT tm.id, t.name as team_name, t.tag as team_tag
      FROM team_members tm
      JOIN teams t ON tm.team_id = t.id
      WHERE tm.user_id = $1 AND tm.is_active = TRUE
    `;
    const params: any[] = [userId];

    if (excludeMemberId !== undefined) {
      query += ' AND tm.id != $2';
      params.push(excludeMemberId);
    }

    const result = await this.pool.query(query, params);

    if (result.rows.length > 0) {
      return {
        isActive: true,
        teamName: result.rows[0].team_name,
        teamTag: result.rows[0].team_tag
      };
    }

    return { isActive: false };
  }

  private mapToEntity(row: any): TeamMember {
    return {
      id: row.id,
      teamId: row.team_id,
      userId: row.user_id,
      gamePlayerId: row.game_player_id,
      role: row.role,
      isActive: row.is_active,
      joinedAt: row.joined_at,
      leftAt: row.left_at
    };
  }

  private mapToEntityWithUser(row: any): TeamMemberWithUser {
    return {
      ...this.mapToEntity(row),
      username: row.username,
      email: row.email,
      userPublicId: row.user_public_id
    };
  }
}
