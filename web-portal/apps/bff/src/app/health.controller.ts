import { Controller, Get, HttpCode } from '@nestjs/common';

export interface HealthStatus {
  status: 'ok';
}

@Controller('health')
export class HealthController {
  @Get()
  @HttpCode(200)
  check(): HealthStatus {
    return { status: 'ok' };
  }
}
