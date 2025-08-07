import axios, { AxiosInstance, AxiosRequestConfig, AxiosResponse } from 'axios';
import { ApiResponse } from '../types';

// API Configuration
const API_BASE_URL = process.env.REACT_APP_API_URL || 'http://localhost:3000/api/v1';

class ApiService {
  private client: AxiosInstance;

  constructor() {
    this.client = axios.create({
      baseURL: API_BASE_URL,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      timeout: 30000, // 30 seconds
    });

    this.setupInterceptors();
  }

  private setupInterceptors(): void {
    // Request interceptor to add auth token
    this.client.interceptors.request.use(
      (config) => {
        const token = localStorage.getItem('auth_token');
        if (token && config.headers) {
          config.headers.Authorization = `Bearer ${token}`;
        }
        return config;
      },
      (error) => Promise.reject(error)
    );

    // Response interceptor to handle common responses
    this.client.interceptors.response.use(
      (response) => response,
      async (error) => {
        if (error.response?.status === 401) {
          // Token expired or invalid
          this.clearAuthToken();
          window.location.href = '/login';
        }
        return Promise.reject(error);
      }
    );
  }

  private setAuthToken(token: string): void {
    localStorage.setItem('auth_token', token);
  }

  private clearAuthToken(): void {
    localStorage.removeItem('auth_token');
    localStorage.removeItem('auth_user');
  }

  // Generic API methods
  async get<T>(url: string, config?: AxiosRequestConfig): Promise<ApiResponse<T>> {
    const response: AxiosResponse<ApiResponse<T>> = await this.client.get(url, config);
    return response.data;
  }

  async post<T>(url: string, data?: any, config?: AxiosRequestConfig): Promise<ApiResponse<T>> {
    const response: AxiosResponse<ApiResponse<T>> = await this.client.post(url, data, config);
    return response.data;
  }

  async put<T>(url: string, data?: any, config?: AxiosRequestConfig): Promise<ApiResponse<T>> {
    const response: AxiosResponse<ApiResponse<T>> = await this.client.put(url, data, config);
    return response.data;
  }

  async patch<T>(url: string, data?: any, config?: AxiosRequestConfig): Promise<ApiResponse<T>> {
    const response: AxiosResponse<ApiResponse<T>> = await this.client.patch(url, data, config);
    return response.data;
  }

  async delete<T>(url: string, config?: AxiosRequestConfig): Promise<ApiResponse<T>> {
    const response: AxiosResponse<ApiResponse<T>> = await this.client.delete(url, config);
    return response.data;
  }

  // Authentication methods
  async login(email: string, password: string) {
    // Mock login for demo purposes
    if (password === 'password') {
      const mockUser = {
        id: 1,
        name: email.includes('admin') ? 'Admin User' : 'Dr. Smith',
        email: email,
        role: email.includes('admin') ? 'administrator' : 'physician',
        department: 'General Medicine',
        can_prescribe: true,
      };
      
      const mockToken = 'mock_jwt_token_' + Date.now();
      const response = {
        success: true,
        message: 'Login successful',
        data: {
          token: mockToken,
          user: mockUser
        }
      };
      
      this.setAuthToken(mockToken);
      localStorage.setItem('auth_user', JSON.stringify(mockUser));
      return response;
    }
    
    return {
      success: false,
      message: 'Invalid credentials',
      data: null
    };
  }

  async logout() {
    this.clearAuthToken();
    return { success: true, message: 'Logged out successfully' };
  }

  async refreshToken() {
    const token = localStorage.getItem('auth_token');
    if (token) {
      return { success: true, data: { token } };
    }
    return { success: false, message: 'No token to refresh' };
  }

  async getCurrentUser() {
    const user = localStorage.getItem('auth_user');
    if (user) {
      return { success: true, data: JSON.parse(user) };
    }
    return { success: false, message: 'No user found' };
  }

  // Patient API methods
  async getPatients(filters?: any) {
    return this.get('/patients', { params: filters });
  }

  async getPatient(id: number) {
    return this.get(`/patients/${id}`);
  }

  async createPatient(data: any) {
    return this.post('/patients', { patient: data });
  }

  async updatePatient(id: number, data: any) {
    return this.put(`/patients/${id}`, { patient: data });
  }

  async deletePatient(id: number) {
    return this.delete(`/patients/${id}`);
  }

  async getPatientFhir(id: number) {
    return this.get(`/patients/${id}/fhir`);
  }

  // Provider API methods
  async getProviders(filters?: any) {
    return this.get('/providers', { params: filters });
  }

  async getProvider(id: number) {
    return this.get(`/providers/${id}`);
  }

  async createProvider(data: any) {
    return this.post('/providers', { provider: data });
  }

  async updateProvider(id: number, data: any) {
    return this.put(`/providers/${id}`, { provider: data });
  }

  async deleteProvider(id: number) {
    return this.delete(`/providers/${id}`);
  }

  // Encounter API methods
  async getEncounters(filters?: any) {
    return this.get('/encounters', { params: filters });
  }

  async getEncounter(id: number) {
    return this.get(`/encounters/${id}`);
  }

  async createEncounter(data: any) {
    return this.post('/encounters', { encounter: data });
  }

  async updateEncounter(id: number, data: any) {
    return this.put(`/encounters/${id}`, { encounter: data });
  }

  async startEncounter(id: number) {
    return this.post(`/encounters/${id}/start`);
  }

  async finishEncounter(id: number) {
    return this.post(`/encounters/${id}/finish`);
  }

  async cancelEncounter(id: number, reason?: string) {
    return this.post(`/encounters/${id}/cancel`, { reason });
  }

  // Observation API methods
  async getObservations(filters?: any) {
    return this.get('/observations', { params: filters });
  }

  async getObservation(id: number) {
    return this.get(`/observations/${id}`);
  }

  async createObservation(data: any) {
    return this.post('/observations', { observation: data });
  }

  async updateObservation(id: number, data: any) {
    return this.put(`/observations/${id}`, { observation: data });
  }

  async getObservationTrending(patientId: number, code: string, days?: number) {
    return this.get('/observations/trending', {
      params: { patient_id: patientId, code, days }
    });
  }

  async getLatestVitals(patientId: number) {
    return this.get(`/observations/vitals/${patientId}`);
  }

  async amendObservation(id: number, newValue: any, reason: string) {
    return this.post(`/observations/${id}/amend`, {
      new_value: newValue,
      reason
    });
  }

  async reviewObservation(id: number) {
    return this.post(`/observations/${id}/review`);
  }

  // Appointment API methods
  async getAppointments(filters?: any) {
    return this.get('/appointments', { params: filters });
  }

  async getAppointment(id: number) {
    return this.get(`/appointments/${id}`);
  }

  async createAppointment(data: any) {
    return this.post('/appointments', { appointment: data });
  }

  async updateAppointment(id: number, data: any) {
    return this.put(`/appointments/${id}`, { appointment: data });
  }

  async confirmAppointment(id: number) {
    return this.post(`/appointments/${id}/confirm`);
  }

  async cancelAppointment(id: number, reason?: string) {
    return this.post(`/appointments/${id}/cancel`, { reason });
  }

  async rescheduleAppointment(id: number, newDatetime: string, reason?: string) {
    return this.post(`/appointments/${id}/reschedule`, {
      new_datetime: newDatetime,
      reason
    });
  }

  async checkInAppointment(id: number) {
    return this.post(`/appointments/${id}/check_in`);
  }

  async markNoShow(id: number) {
    return this.post(`/appointments/${id}/no_show`);
  }

  async getAvailableSlots(providerId: number, date: string, duration?: number) {
    return this.get('/appointments/available_slots', {
      params: { provider_id: providerId, date, duration }
    });
  }

  async getProviderSchedule(providerId: number, date?: string) {
    return this.get(`/appointments/schedule/${providerId}`, {
      params: { date }
    });
  }

  // FHIR API methods
  async getFhirPatients(params?: any) {
    return this.get('/fhir/Patient', { params });
  }

  async getFhirPatient(id: string) {
    return this.get(`/fhir/Patient/${id}`);
  }

  async getFhirObservations(params?: any) {
    return this.get('/fhir/Observation', { params });
  }

  async getFhirObservation(id: string) {
    return this.get(`/fhir/Observation/${id}`);
  }

  // Clinical Decision Support
  async evaluateDecisionSupport(data: any) {
    return this.post('/clinical/decision_support', data);
  }

  async checkDrugInteractions(medicationIds: number[]) {
    return this.get('/clinical/drug_interactions', {
      params: { medication_ids: medicationIds }
    });
  }

  async getAllergyAlerts(patientId: number, medicationName: string) {
    return this.get('/clinical/allergy_alerts', {
      params: { patient_id: patientId, medication: medicationName }
    });
  }

  // Audit and Reporting
  async getAuditLogs(filters?: any) {
    return this.get('/admin/audit_logs', { params: filters });
  }

  async getPatientSummary(patientId: number) {
    return this.get(`/reports/patient_summary/${patientId}`);
  }

  async getEncounterSummary(encounterId: number) {
    return this.get(`/reports/encounter_summary/${encounterId}`);
  }

  async getSystemUsage() {
    return this.get('/reports/system_usage');
  }

  // File upload helper
  async uploadFile(file: File, endpoint: string): Promise<ApiResponse> {
    const formData = new FormData();
    formData.append('file', file);

    return this.post(endpoint, formData, {
      headers: {
        'Content-Type': 'multipart/form-data',
      },
    });
  }
}

// Export singleton instance
export const apiService = new ApiService();
export default apiService;