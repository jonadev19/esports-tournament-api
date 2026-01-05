import type { Pool } from 'pg';
import type { IUserRepository, User } from '../../domain/repositories/IUserRepository.ts';

export class PostgresUserRepository implements IUserRepository {
  constructor(private pool: Pool) {}

  async findById(id: number): Promise<User | null> {
    const result = await this.pool.query(
      'SELECT id, public_id, username, email FROM users WHERE id = $1',
      [id]
    );

    if (result.rows.length === 0) {
      return null;
    }

    return {
      id: result.rows[0].id,
      publicId: result.rows[0].public_id,
      username: result.rows[0].username,
      email: result.rows[0].email
    };
  }

  async exists(id: number): Promise<boolean> {
    const result = await this.pool.query(
      'SELECT 1 FROM users WHERE id = $1 LIMIT 1',
      [id]
    );
    return result.rows.length > 0;
  }
}
