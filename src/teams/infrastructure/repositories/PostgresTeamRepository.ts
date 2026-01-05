import type { Pool } from 'pg';
import type { ITeamRepository, CreateTeamData } from '../../domain/repositories/ITeamRepository.ts';
import type { Team, TeamWithOwner } from '../../domain/entities/Team.ts';

export class PostgresTeamRepository implements ITeamRepository {
  constructor(private pool: Pool) {}

  async create(data: CreateTeamData): Promise<Team> {
    const result = await this.pool.query(
      `INSERT INTO teams (name, tag, logo_url, owner_id)
       VALUES ($1, $2, $3, $4)
       RETURNING id, public_id, name, tag, logo_url, owner_id, is_active, created_at, updated_at`,
      [data.name, data.tag, data.logoUrl, data.ownerId]
    );

    return this.mapToEntity(result.rows[0]);
  }

  async findById(id: string): Promise<TeamWithOwner | null> {
    const result = await this.pool.query(
      `SELECT t.id, t.public_id, t.name, t.tag, t.logo_url, t.owner_id, 
              t.is_active, t.created_at, t.updated_at,
              u.username as owner_username, u.email as owner_email
       FROM teams t
       LEFT JOIN users u ON t.owner_id = u.id
       WHERE t.public_id::text = $1 OR t.id::text = $1`,
      [id]
    );

    if (result.rows.length === 0) {
      return null;
    }

    return this.mapToEntityWithOwner(result.rows[0]);
  }

  async findAll(activeOnly = true): Promise<TeamWithOwner[]> {
    let query = `
      SELECT t.id, t.public_id, t.name, t.tag, t.logo_url, t.owner_id, 
             t.is_active, t.created_at, t.updated_at,
             u.username as owner_username
      FROM teams t
      LEFT JOIN users u ON t.owner_id = u.id
    `;

    if (activeOnly) {
      query += ' WHERE t.is_active = TRUE';
    }

    query += ' ORDER BY t.created_at DESC';

    const result = await this.pool.query(query);
    return result.rows.map(row => this.mapToEntityWithOwner(row));
  }

  async update(id: number, data: Partial<CreateTeamData>): Promise<Team | null> {
    const fields: string[] = [];
    const values: any[] = [];
    let paramCount = 1;

    if (data.name !== undefined) {
      fields.push(`name = $${paramCount}`);
      values.push(data.name);
      paramCount++;
    }

    if (data.tag !== undefined) {
      fields.push(`tag = $${paramCount}`);
      values.push(data.tag);
      paramCount++;
    }

    if (data.logoUrl !== undefined) {
      fields.push(`logo_url = $${paramCount}`);
      values.push(data.logoUrl);
      paramCount++;
    }

    if (fields.length === 0) {
      return null;
    }

    values.push(id);
    const query = `
      UPDATE teams
      SET ${fields.join(', ')}, updated_at = CURRENT_TIMESTAMP
      WHERE id = $${paramCount}
      RETURNING *
    `;

    const result = await this.pool.query(query, values);
    return result.rows.length > 0 ? this.mapToEntity(result.rows[0]) : null;
  }

  async deactivate(id: number): Promise<boolean> {
    const result = await this.pool.query(
      `UPDATE teams SET is_active = FALSE, updated_at = CURRENT_TIMESTAMP WHERE id = $1`,
      [id]
    );
    return result.rowCount !== null && result.rowCount > 0;
  }

  async existsByName(name: string): Promise<boolean> {
    const result = await this.pool.query(
      'SELECT 1 FROM teams WHERE name = $1 LIMIT 1',
      [name]
    );
    return result.rows.length > 0;
  }

  async existsByTag(tag: string): Promise<boolean> {
    const result = await this.pool.query(
      'SELECT 1 FROM teams WHERE tag = $1 LIMIT 1',
      [tag]
    );
    return result.rows.length > 0;
  }

  private mapToEntity(row: any): Team {
    return {
      id: row.id,
      publicId: row.public_id,
      name: row.name,
      tag: row.tag,
      logoUrl: row.logo_url,
      ownerId: row.owner_id,
      isActive: row.is_active,
      createdAt: row.created_at,
      updatedAt: row.updated_at
    };
  }

  private mapToEntityWithOwner(row: any): TeamWithOwner {
    return {
      ...this.mapToEntity(row),
      ownerUsername: row.owner_username,
      ownerEmail: row.owner_email
    };
  }
}
