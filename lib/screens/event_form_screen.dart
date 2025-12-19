import 'package:flutter/material.dart';
import '../models/event.dart';

class EventFormScreen extends StatefulWidget {
  final Event? existingEvent;
  final DateTime? selectedDate;

  const EventFormScreen({
    super.key,
    this.existingEvent,
    this.selectedDate,
  });

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  DateTime _startTime = DateTime.now();
  DateTime _endTime = DateTime.now().add(const Duration(hours: 1));
  bool _isAllDay = false;
  bool _hasReminder = false;
  int _reminderMinutes = 15;

  @override
  void initState() {
    super.initState();
    
    if (widget.existingEvent != null) {
      final event = widget.existingEvent!;
      _titleController.text = event.title;
      _descriptionController.text = event.description;
      _startTime = event.startTime;
      _endTime = event.endTime;
      _isAllDay = event.isAllDay;
      _reminderMinutes = event.reminderMinutes;
      _hasReminder = _reminderMinutes > 0;
    } else if (widget.selectedDate != null) {
      final date = widget.selectedDate!;
      _startTime = DateTime(date.year, date.month, date.day, 9, 0);
      _endTime = DateTime(date.year, date.month, date.day, 10, 0);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectStartTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startTime),
    );
    
    if (picked != null) {
      setState(() {
        _startTime = DateTime(
          _startTime.year,
          _startTime.month,
          _startTime.day,
          picked.hour,
          picked.minute,
        );
        _endTime = _startTime.add(const Duration(hours: 1));
      });
    }
  }

  Future<void> _selectEndTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_endTime),
    );
    
    if (picked != null) {
      setState(() {
        _endTime = DateTime(
          _endTime.year,
          _endTime.month,
          _endTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    
    if (picked != null) {
      setState(() {
        _startTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _startTime.hour,
          _startTime.minute,
        );
        _endTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _endTime.hour,
          _endTime.minute,
        );
      });
    }
  }

  void _saveEvent() {
    if (_formKey.currentState!.validate()) {
      if (_endTime.isBefore(_startTime)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('结束时间必须晚于开始时间'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final event = Event(
        id: widget.existingEvent?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        startTime: _startTime,
        endTime: _endTime,
        isAllDay: _isAllDay,
        reminderMinutes: _hasReminder ? _reminderMinutes : 0,
      );

      Navigator.pop(context, event);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingEvent == null ? '添加日程' : '编辑日程'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveEvent,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: '标题 *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.title),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '请输入标题';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 全天选项
              SwitchListTile(
                title: const Text('全天事件'),
                value: _isAllDay,
                onChanged: (value) {
                  setState(() {
                    _isAllDay = value;
                  });
                },
              ),
              const SizedBox(height: 10),

              // 日期选择
              ListTile(
                leading: const Icon(Icons.calendar_today),
                title: const Text('日期'),
                subtitle: Text(
                  '${_startTime.year}-${_startTime.month.toString().padLeft(2, '0')}-${_startTime.day.toString().padLeft(2, '0')}',
                ),
                onTap: () => _selectDate(context),
              ),

              // 时间选择
              if (!_isAllDay) ...[
                ListTile(
                  leading: const Icon(Icons.access_time),
                  title: const Text('开始时间'),
                  subtitle: Text(
                    '${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')}',
                  ),
                  onTap: () => _selectStartTime(context),
                ),
                ListTile(
                  leading: const Icon(Icons.access_time),
                  title: const Text('结束时间'),
                  subtitle: Text(
                    '${_endTime.hour.toString().padLeft(2, '0')}:${_endTime.minute.toString().padLeft(2, '0')}',
                  ),
                  onTap: () => _selectEndTime(context),
                ),
              ],

              const SizedBox(height: 20),

              // 备注
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: '备注',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.note),
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
                minLines: 2,
              ),

              const SizedBox(height: 20),

              // 提醒设置 - 优化版
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.notifications_active, color: Colors.blue),
                          const SizedBox(width: 12),
                          const Text(
                            '提醒设置',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Switch(
                            value: _hasReminder,
                            activeColor: Colors.blue,
                            onChanged: (value) {
                              setState(() {
                                _hasReminder = value;
                              });
                            },
                          ),
                        ],
                      ),
                      
                      if (_hasReminder) ...[
                        const SizedBox(height: 16),
                        
                        // 当前选择显示
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline, color: Colors.blue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '将在事件开始前 $_reminderMinutes 分钟提醒您',
                                  style: const TextStyle(
                                    color: Colors.blue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 20),
                        const Text(
                          '选择提醒时间：',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 12),
                        
                        // 滑块
                        Slider(
                          value: _reminderMinutes.toDouble(),
                          min: 5,
                          max: 60,
                          divisions: 11,
                          label: '$_reminderMinutes 分钟',
                          onChanged: (value) {
                            setState(() {
                              _reminderMinutes = value.round();
                            });
                          },
                          activeColor: Colors.blue,
                          inactiveColor: Colors.blue[100],
                        ),
                        
                        // 快捷按钮
                        const SizedBox(height: 16),
                        const Text(
                          '快捷选择：',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [5, 10, 15, 30, 45, 60].map((minutes) {
                            return ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _reminderMinutes = minutes;
                                });
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _reminderMinutes == minutes
                                    ? Colors.blue
                                    : Colors.grey[200],
                                foregroundColor: _reminderMinutes == minutes
                                    ? Colors.white
                                    : Colors.grey[700],
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                elevation: _reminderMinutes == minutes ? 2 : 0,
                              ),
                              child: Text('${minutes}分钟'),
                            );
                          }).toList(),
                        ),
                        
                        const SizedBox(height: 8),
                        const Text(
                          '提示：滑动滑块或点击按钮选择提醒时间',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        const Padding(
                          padding: EdgeInsets.only(left: 36),
                          child: Text(
                            '关闭提醒后，事件开始时不会收到通知',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // 保存按钮（底部）
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saveEvent,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    '保存日程',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}